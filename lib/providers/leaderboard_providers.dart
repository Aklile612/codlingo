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
  final String selectedPeriod; // 'weekly' or 'monthly'

  const LeaderboardState({
    this.entries = const [],
    this.me,
    this.periodEndsAt,
    this.isLoading = false,
    this.errorMessage,
    this.selectedPeriod = 'weekly',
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

  LeaderboardState copyWith({
    List<LeagueEntryEntity>? entries,
    LeagueEntryEntity? me,
    bool clearMe = false,
    DateTime? periodEndsAt,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? selectedPeriod,
  }) {
    return LeaderboardState(
      entries: entries ?? this.entries,
      me: clearMe ? null : (me ?? this.me),
      periodEndsAt: periodEndsAt ?? this.periodEndsAt,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
    );
  }
}

class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  LeaderboardNotifier(this._backendApi, this._ref) : super(const LeaderboardState()) {
    _ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status != AuthStatus.authenticated) {
        state = const LeaderboardState();
      } else if (previous?.user?.weeklyXp != next.user?.weeklyXp) {
        // XP was just collected; the user's rank may have changed.
        refreshLeaderboard();
      }
    });
    refreshLeaderboard();
  }

  final BackendApiService _backendApi;
  final Ref _ref;

  void switchPeriod(String period) {
    if (period == state.selectedPeriod) return;
    state = LeaderboardState(selectedPeriod: period, isLoading: true);
    refreshLeaderboard();
  }

  Future<void> refreshLeaderboard() async {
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
        leagueTier: user.leagueTier,
        currentStreak: user.currentStreak,
      );
      state = state.copyWith(entries: [me], me: me, isLoading: false, clearErrorMessage: true);
      return;
    }

    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final data = await _backendApi.fetchLeaderboard(period: state.selectedPeriod);
      final entries =
          (data['entries'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((raw) => LeagueEntryEntity.fromMap(Map<String, dynamic>.from(raw)))
              .where((entry) => entry.userId.isNotEmpty)
              .toList();
      final rawMe = data['me'];

      state = state.copyWith(
        entries: entries,
        me: rawMe is Map ? LeagueEntryEntity.fromMap(Map<String, dynamic>.from(rawMe)) : null,
        clearMe: rawMe is! Map,
        periodEndsAt: DateTime.tryParse('${data['period_ends_at']}')?.toLocal(),
        isLoading: false,
        clearErrorMessage: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: BackendApiService.describeError(error),
      );
    }
  }
}

final leaderboardProvider = StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  return LeaderboardNotifier(ref.watch(backendApiServiceProvider), ref);
});
