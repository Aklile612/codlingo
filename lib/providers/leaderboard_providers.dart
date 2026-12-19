import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/services/backend_api_service.dart';
import '../domain/entities/league_entry_entity.dart';
import 'auth_providers.dart';

class LeaderboardState {
  final List<LeagueEntryEntity> entries;
  final LeagueEntryEntity? me;
  final DateTime? periodEndsAt;
  final bool isLoading;
  final String? errorMessage;

  const LeaderboardState({
    this.entries = const [],
    this.me,
    this.periodEndsAt,
    this.isLoading = false,
    this.errorMessage,
  });

  /// The entry just above the user, to show how close the next rank is.
  LeagueEntryEntity? get rival {
    final mine = me;
    if (mine == null || mine.rank <= 1) return null;
    for (final entry in entries) {
      if (entry.rank == mine.rank - 1) return entry;
    }
    return null;
  }
}

/// This week's league. It resets every Monday.
class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  LeaderboardNotifier(this._backend, this._ref) : super(const LeaderboardState()) {
    _ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status != AuthStatus.authenticated) {
        state = const LeaderboardState();
      } else if (previous?.user?.weeklyXp != next.user?.weeklyXp) {
        // XP was just collected; the user's rank may have changed.
        refresh();
      }
    });
    refresh();
  }

  final BackendApiService _backend;
  final Ref _ref;

  Future<void> refresh() async {
    final auth = _ref.read(authProvider);
    final user = auth.user;
    if (user == null) return;

    if (auth.isDemo) {
      final me = LeagueEntryEntity(
        userId: user.id,
        username: user.githubUsername,
        avatarUrl: user.avatarUrl,
        weeklyXp: user.weeklyXp,
        rank: 1,
        currentStreak: user.currentStreak,
      );
      state = LeaderboardState(entries: [me], me: me);
      return;
    }

    state = LeaderboardState(
      entries: state.entries,
      me: state.me,
      periodEndsAt: state.periodEndsAt,
      isLoading: true,
    );
    try {
      final data = await _backend.fetchLeaderboard(period: 'weekly');
      final entries =
          (data['entries'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((raw) => LeagueEntryEntity.fromMap(Map<String, dynamic>.from(raw)))
              .where((entry) => entry.userId.isNotEmpty)
              .toList();
      final rawMe = data['me'];
      state = LeaderboardState(
        entries: entries,
        me: rawMe is Map ? LeagueEntryEntity.fromMap(Map<String, dynamic>.from(rawMe)) : null,
        periodEndsAt: DateTime.tryParse('${data['period_ends_at']}')?.toLocal(),
      );
    } catch (error) {
      state = LeaderboardState(
        entries: state.entries,
        me: state.me,
        periodEndsAt: state.periodEndsAt,
        errorMessage: BackendApiService.describeError(error),
      );
    }
  }
}

final leaderboardProvider = StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  return LeaderboardNotifier(ref.watch(backendApiServiceProvider), ref);
});
