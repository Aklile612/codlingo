import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/entities/quest_entity.dart';
import 'auth_providers.dart';

// Daily quests state
class QuestsState {
  final List<QuestEntity> quests;
  final List<QuestEntity> weeklyQuests;
  final bool isLoading;
  final DateTime lastRefreshed;

  const QuestsState({
    this.quests = const [],
    this.weeklyQuests = const [],
    this.isLoading = false,
    required this.lastRefreshed,
  });

  int get completedCount => quests.where((q) => q.isCompleted).length;
  int get totalCount => quests.length;
  double get overallProgress =>
      totalCount > 0 ? completedCount / totalCount : 0.0;
  int get totalXpAvailable =>
      quests.fold(0, (sum, q) => sum + q.xpReward);
  int get xpEarned =>
      quests.where((q) => q.isCompleted).fold(0, (sum, q) => sum + q.xpReward);
  bool get allCompleted => completedCount == totalCount && totalCount > 0;

  QuestsState copyWith({
    List<QuestEntity>? quests,
    List<QuestEntity>? weeklyQuests,
    bool? isLoading,
    DateTime? lastRefreshed,
  }) {
    return QuestsState(
      quests: quests ?? this.quests,
      weeklyQuests: weeklyQuests ?? this.weeklyQuests,
      isLoading: isLoading ?? this.isLoading,
      lastRefreshed: lastRefreshed ?? this.lastRefreshed,
    );
  }
}

// Quest Notifier
class QuestNotifier extends StateNotifier<QuestsState> {
  final Ref _ref;

  QuestNotifier(this._ref)
      : super(QuestsState(lastRefreshed: DateTime.now())) {
    _loadDailyQuests();
  }

  void _loadDailyQuests() {
    final today = DateTime.now();
    final quests = QuestEntity.generateDailyQuests(today);
    final weeklyQuests = QuestEntity.generateWeeklyQuests(today);
    state = state.copyWith(quests: quests, weeklyQuests: weeklyQuests, lastRefreshed: today);
  }

  /// Complete a quest
  void completeQuest(String questId) {
    final updatedQuests = state.quests.map((quest) {
      if (quest.id == questId && !quest.isCompleted) {
        final completedQuest = quest.copyWith(
          isCompleted: true,
          currentCount: quest.targetCount,
          completedAt: DateTime.now(),
        );

        // Award XP
        final authNotifier = _ref.read(authProvider.notifier);
        authNotifier.updateUserStats(xpGain: quest.xpReward);

        return completedQuest;
      }
      return quest;
    }).toList();

    final updatedWeeklyQuests = state.weeklyQuests.map((quest) {
      if (quest.id == questId && !quest.isCompleted) {
        final completedQuest = quest.copyWith(
          isCompleted: true,
          currentCount: quest.targetCount,
          completedAt: DateTime.now(),
        );

        // Award XP
        final authNotifier = _ref.read(authProvider.notifier);
        authNotifier.updateUserStats(xpGain: quest.xpReward);

        return completedQuest;
      }
      return quest;
    }).toList();

    state = state.copyWith(quests: updatedQuests, weeklyQuests: updatedWeeklyQuests);
  }

  /// Update quest progress (partial completion)
  void updateQuestProgress(String questId, int newCount) {
    final updatedQuests = state.quests.map((quest) {
      if (quest.id == questId) {
        final completed = newCount >= quest.targetCount;
        return quest.copyWith(
          currentCount: newCount,
          isCompleted: completed,
          completedAt: completed ? DateTime.now() : null,
        );
      }
      return quest;
    }).toList();

    state = state.copyWith(quests: updatedQuests);
  }

  /// Refresh quests (re-check GitHub activity)
  Future<void> refreshQuests() async {
    state = state.copyWith(isLoading: true);

    try {
      final user = _ref.read(currentUserProvider);
      if (user != null && user.githubUsername != 'codlingo_demo') {
        final githubApi = _ref.read(githubApiServiceProvider);

        final events = await githubApi.fetchTodayEvents(user.githubUsername);
        final weeklyEvents = await githubApi.fetchRecentEvents(
          user.githubUsername,
          daysBack: 7,
        );
        
        final commits = githubApi.countCommitsFromEvents(events);
        final prs = githubApi.countPRsFromEvents(events);
        final reviews = githubApi.countReviewsFromEvents(events);
        final issues = githubApi.countIssuesClosedFromEvents(events);

        final weeklyCommits = githubApi.countCommitsFromEvents(weeklyEvents);
        final weeklyPrs = githubApi.countPRsFromEvents(weeklyEvents);
        final weeklyReviews = githubApi.countReviewsFromEvents(weeklyEvents);
        final weeklyIssues = githubApi.countIssuesClosedFromEvents(weeklyEvents);

        final updatedQuests = state.quests.map((quest) {
          switch (quest.type) {
            case QuestType.commit:
              return quest.copyWith(
                currentCount: commits,
                isCompleted: commits >= quest.targetCount,
              );
            case QuestType.pullRequest:
              return quest.copyWith(
                currentCount: prs,
                isCompleted: prs >= quest.targetCount,
              );
            case QuestType.codeReview:
              return quest.copyWith(
                currentCount: reviews,
                isCompleted: reviews >= quest.targetCount,
              );
            case QuestType.issueFix:
              return quest.copyWith(
                currentCount: issues,
                isCompleted: issues >= quest.targetCount,
              );
          }
        }).toList();

        // For demo purposes, we will update weekly quests with the same values since
        // the APIs simply recount today's events. Ideally, we would fetch the last 7 days events.
        final updatedWeeklyQuests = state.weeklyQuests.map((quest) {
          switch (quest.type) {
            case QuestType.commit:
              return quest.copyWith(
                currentCount: weeklyCommits,
                isCompleted: weeklyCommits >= quest.targetCount,
              );
            case QuestType.pullRequest:
              return quest.copyWith(
                currentCount: weeklyPrs,
                isCompleted: weeklyPrs >= quest.targetCount,
              );
            case QuestType.codeReview:
              return quest.copyWith(
                currentCount: weeklyReviews,
                isCompleted: weeklyReviews >= quest.targetCount,
              );
            case QuestType.issueFix:
              return quest.copyWith(
                currentCount: weeklyIssues,
                isCompleted: weeklyIssues >= quest.targetCount,
              );
          }
        }).toList();

        state = state.copyWith(
          quests: updatedQuests,
          weeklyQuests: updatedWeeklyQuests,
          isLoading: false,
          lastRefreshed: DateTime.now(),
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      debugPrint('GITHUB REFRESH CATCH ERROR: $e');
      state = state.copyWith(isLoading: false);
    }
  }
}

// Providers
final questsProvider =
    StateNotifierProvider<QuestNotifier, QuestsState>((ref) {
  return QuestNotifier(ref);
});

final completedQuestsCountProvider = Provider<int>((ref) {
  return ref.watch(questsProvider).completedCount;
});

final questProgressProvider = Provider<double>((ref) {
  return ref.watch(questsProvider).overallProgress;
});
