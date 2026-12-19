import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/services/backend_api_service.dart';
import '../domain/entities/quest_entity.dart';
import '../domain/services/gamification_service.dart';
import 'auth_providers.dart';

/// What a claim paid out, for the celebration sheet.
class ClaimOutcome {
  final int xpEarned;
  final int totalXp;
  final int level;
  final bool leveledUp;
  final List<QuestEntity> claimed;

  const ClaimOutcome({
    required this.xpEarned,
    required this.totalXp,
    required this.level,
    required this.leveledUp,
    required this.claimed,
  });
}

class QuestsState {
  final List<QuestEntity> daily;
  final List<QuestEntity> weekly;
  final bool isLoading;
  final bool isClaiming;
  final bool fromServer;
  final DateTime? lastSynced;
  final DateTime? weekEndsAt;
  final String? notice;

  const QuestsState({
    this.daily = const [],
    this.weekly = const [],
    this.isLoading = false,
    this.isClaiming = false,
    this.fromServer = false,
    this.lastSynced,
    this.weekEndsAt,
    this.notice,
  });

  factory QuestsState.initial() => QuestsState(
    daily: QuestEntity.catalog.where((q) => q.period == QuestPeriod.daily).toList(),
    weekly: QuestEntity.catalog.where((q) => q.period == QuestPeriod.weekly).toList(),
  );

  List<QuestEntity> get all => [...daily, ...weekly];

  int get dailyDone => daily.where((q) => q.isCompleted).length;
  int get claimableXp => all.where((q) => q.isClaimable).fold(0, (sum, q) => sum + q.xpReward);
  List<QuestEntity> get claimable => all.where((q) => q.isClaimable).toList();
  bool get canClaim => fromServer && claimableXp > 0;

  QuestsState copyWith({
    List<QuestEntity>? daily,
    List<QuestEntity>? weekly,
    bool? isLoading,
    bool? isClaiming,
    bool? fromServer,
    DateTime? lastSynced,
    DateTime? weekEndsAt,
    String? notice,
    bool clearNotice = false,
  }) {
    return QuestsState(
      daily: daily ?? this.daily,
      weekly: weekly ?? this.weekly,
      isLoading: isLoading ?? this.isLoading,
      isClaiming: isClaiming ?? this.isClaiming,
      fromServer: fromServer ?? this.fromServer,
      lastSynced: lastSynced ?? this.lastSynced,
      weekEndsAt: weekEndsAt ?? this.weekEndsAt,
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }
}

class QuestNotifier extends StateNotifier<QuestsState> {
  QuestNotifier(this._ref) : super(QuestsState.initial()) {
    _ref.listen<AuthState>(authProvider, (previous, next) {
      final wasIn = previous?.status == AuthStatus.authenticated;
      final isIn = next.status == AuthStatus.authenticated;
      if (isIn && !wasIn) refresh();
      if (!isIn && wasIn) state = QuestsState.initial();
    });
    if (_ref.read(authProvider).status == AuthStatus.authenticated) {
      Future.microtask(refresh);
    }
  }

  final Ref _ref;

  BackendApiService get _backend => _ref.read(backendApiServiceProvider);

  /// Whether the quest with [id] is finished and not yet collected.
  bool isClaimable(String id) => state.all.any((q) => q.id == id && q.isClaimable);

  /// Re-reads progress. The server measures it from GitHub; if the server is
  /// unreachable the app counts what it can from the events feed itself.
  Future<void> refresh() async {
    final auth = _ref.read(authProvider);
    final user = auth.user;
    if (user == null || state.isLoading) return;

    if (auth.isDemo) {
      state = _demoState();
      return;
    }

    state = state.copyWith(isLoading: true, clearNotice: true);
    try {
      final board = await _backend.fetchQuestBoard();
      // Signed out (or in as someone else) while the board was loading.
      if (_ref.read(authProvider).accessToken != auth.accessToken) return;
      _applyBoard(board);
    } catch (error) {
      debugPrint('Quest board unavailable: $error');
      await _refreshLocally(BackendApiService.describeError(error));
    }
  }

  void _applyBoard(Map<String, dynamic> board) {
    final quests =
        (board['quests'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((raw) => QuestEntity.fromBackend(Map<String, dynamic>.from(raw)))
            .toList();

    state = state.copyWith(
      daily: quests.where((q) => q.period == QuestPeriod.daily).toList(),
      weekly: quests.where((q) => q.period == QuestPeriod.weekly).toList(),
      isLoading: false,
      fromServer: true,
      lastSynced: DateTime.now(),
      weekEndsAt: DateTime.tryParse('${board['week_ends_at']}')?.toLocal(),
      clearNotice: true,
    );

    final totalXp = board['total_xp'];
    final weeklyXp = board['weekly_xp'];
    _ref
        .read(authProvider.notifier)
        .applyProgress(
          totalXp: totalXp is num ? totalXp.toInt() : null,
          weeklyXp: weeklyXp is num ? weeklyXp.toInt() : null,
        );
  }

  Future<void> _refreshLocally(String reason) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    try {
      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day);
      final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
      final github = _ref.read(githubApiServiceProvider);
      final today = await github.fetchActivitySince(user.githubUsername, dayStart);
      final week = await github.fetchActivitySince(user.githubUsername, weekStart);
      final activeDays =
          GamificationService.currentWeek(
            user.contributionCounts,
            now,
          ).where((day) => day.isActive).length;

      int progressFor(QuestEntity quest) {
        final isWeekly = quest.period == QuestPeriod.weekly;
        final activity = isWeekly ? week : today;
        switch (quest.type) {
          case QuestType.commit:
            return activity.commits;
          case QuestType.pullRequest:
            return activity.pullRequests;
          case QuestType.codeReview:
            return activity.reviews;
          case QuestType.issueFix:
            return activity.issuesClosed;
          case QuestType.mergedFix:
            // The events feed can't tell which merged PRs fixed an issue.
            return 0;
          case QuestType.activeDays:
            return activeDays;
        }
      }

      QuestEntity measure(QuestEntity quest) =>
          quest.copyWith(currentCount: progressFor(quest).clamp(0, quest.targetCount));

      final base = QuestsState.initial();
      state = state.copyWith(
        daily: base.daily.map(measure).toList(),
        weekly: base.weekly.map(measure).toList(),
        isLoading: false,
        fromServer: false,
        lastSynced: DateTime.now(),
        notice:
            '$reason\nProgress below is read straight from GitHub. '
            'Collecting XP needs the server.',
      );
    } catch (error) {
      debugPrint('Local quest progress failed: $error');
      state = state.copyWith(isLoading: false, fromServer: false, notice: reason);
    }
  }

  /// Collects XP for every finished quest. Returns null if nothing was paid.
  Future<ClaimOutcome?> claimAll() async {
    final auth = _ref.read(authProvider);
    if (auth.user == null || state.isClaiming) return null;

    if (auth.isDemo) return _claimDemo();

    state = state.copyWith(isClaiming: true, clearNotice: true);
    try {
      final response = await _backend.claimQuests();
      final results = (response['results'] as List<dynamic>? ?? const []).whereType<Map>();
      final statusByKey = {for (final result in results) '${result['key']}': '${result['status']}'};
      final paidKeys =
          statusByKey.entries
              .where((entry) => entry.value == 'claimed')
              .map((entry) => entry.key)
              .toSet();

      QuestEntity mark(QuestEntity quest) {
        final status = statusByKey[quest.id];
        return status == 'claimed' || status == 'already_claimed'
            ? quest.copyWith(isClaimed: true)
            : quest;
      }

      final claimed = state.all.where((q) => paidKeys.contains(q.id)).toList();
      state = state.copyWith(
        daily: state.daily.map(mark).toList(),
        weekly: state.weekly.map(mark).toList(),
        isClaiming: false,
      );

      int asInt(dynamic value) => value is num ? value.toInt() : 0;
      final totalXp = asInt(response['total_xp']);
      _ref
          .read(authProvider.notifier)
          .applyProgress(totalXp: totalXp, weeklyXp: asInt(response['weekly_xp']));

      final earned = asInt(response['xp_earned']);
      if (earned == 0) {
        state = state.copyWith(
          notice:
              "GitHub doesn't show new finished quests yet. "
              'Fresh activity can take a few minutes to appear.',
        );
        // The board may have been optimistic; re-measure.
        await refresh();
        return null;
      }

      return ClaimOutcome(
        xpEarned: earned,
        totalXp: totalXp,
        level: asInt(response['level']),
        leveledUp: response['leveled_up'] == true,
        claimed: claimed,
      );
    } catch (error) {
      state = state.copyWith(isClaiming: false, notice: BackendApiService.describeError(error));
      return null;
    }
  }

  // ── Demo ─────────────────────────────────────────────────

  QuestsState _demoState() {
    const progress = {
      'daily_commit': 1,
      'daily_review': 1,
      'daily_pr': 0,
      'daily_issue': 0,
      'weekly_active_days': 4,
      'weekly_prs': 2,
      'weekly_issues': 1,
      'weekly_merged_fix': 0,
    };
    QuestEntity seed(QuestEntity quest) => quest.copyWith(
      currentCount: progress[quest.id] ?? 0,
      isClaimed: quest.id == 'daily_commit',
    );
    final base = QuestsState.initial();
    return QuestsState(
      daily: base.daily.map(seed).toList(),
      weekly: base.weekly.map(seed).toList(),
      fromServer: true,
      lastSynced: DateTime.now(),
      notice: 'Sample data. Sign in with GitHub to track your own work.',
    );
  }

  ClaimOutcome? _claimDemo() {
    final user = _ref.read(currentUserProvider);
    final claimable = state.claimable;
    if (user == null || claimable.isEmpty) return null;

    final earned = claimable.fold(0, (sum, q) => sum + q.xpReward);
    final ids = claimable.map((q) => q.id).toSet();
    QuestEntity mark(QuestEntity q) => ids.contains(q.id) ? q.copyWith(isClaimed: true) : q;
    state = state.copyWith(
      daily: state.daily.map(mark).toList(),
      weekly: state.weekly.map(mark).toList(),
    );

    final totalXp = user.xp + earned;
    _ref
        .read(authProvider.notifier)
        .applyProgress(totalXp: totalXp, weeklyXp: user.weeklyXp + earned);
    return ClaimOutcome(
      xpEarned: earned,
      totalXp: totalXp,
      level: GamificationService.levelFor(totalXp),
      leveledUp: GamificationService.levelFor(totalXp) > user.level,
      claimed: claimable,
    );
  }
}

final questsProvider = StateNotifierProvider<QuestNotifier, QuestsState>((ref) {
  return QuestNotifier(ref);
});
