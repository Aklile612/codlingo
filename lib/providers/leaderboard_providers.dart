import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/services/backend_api_service.dart';
import '../domain/entities/league_entry_entity.dart';
import 'auth_providers.dart';

// Leaderboard State
class LeaderboardState {
  final List<LeagueEntryEntity> entries;
  final bool isLoading;
  final String? errorMessage;
  final String selectedPeriod; // 'weekly' or 'monthly'

  const LeaderboardState({
    this.entries = const [],
    this.isLoading = false,
    this.errorMessage,
    this.selectedPeriod = 'weekly',
  });

  LeaderboardState copyWith({
    List<LeagueEntryEntity>? entries,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? selectedPeriod,
  }) {
    return LeaderboardState(
      entries: entries ?? this.entries,
      isLoading: isLoading ?? this.isLoading,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
    );
  }
}

class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  LeaderboardNotifier(this._backendApi, this._ref)
      : super(const LeaderboardState()) {
    refreshLeaderboard();
  }

  final BackendApiService _backendApi;
  final Ref _ref;

  void switchPeriod(String period) {
    state = state.copyWith(selectedPeriod: period);
    refreshLeaderboard();
  }

  Future<void> refreshLeaderboard() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);

    try {
      final rawEntries = await _backendApi.fetchLeaderboard(
        period: state.selectedPeriod,
      );

      final entries = rawEntries
          .map(LeagueEntryEntity.fromMap)
          .where((entry) => entry.userId.isNotEmpty)
          .toList();

      final currentUser = _ref.read(currentUserProvider);
      if (entries.isEmpty && currentUser != null) {
        entries.add(
          LeagueEntryEntity(
            userId: currentUser.id,
            username: currentUser.githubUsername,
            avatarUrl: currentUser.avatarUrl,
            weeklyXp: state.selectedPeriod == 'monthly'
                ? currentUser.xp
                : currentUser.weeklyXp,
            rank: 1,
            leagueTier: currentUser.leagueTier,
            currentStreak: currentUser.currentStreak,
          ),
        );
      }

      final rankedEntries = entries
          .asMap()
          .entries
          .map(
            (entry) => LeagueEntryEntity(
              userId: entry.value.userId,
              username: entry.value.username,
              avatarUrl: entry.value.avatarUrl,
              weeklyXp: entry.value.weeklyXp,
              rank: entry.key + 1,
              leagueTier: entry.value.leagueTier,
              currentStreak: entry.value.currentStreak,
            ),
          )
          .toList();

      state = state.copyWith(
        entries: rankedEntries,
        isLoading: false,
        clearErrorMessage: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        entries: const [],
        errorMessage: 'Failed to load leaderboard',
      );
    }
  }
}

final leaderboardProvider =
    StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  final backendApi = ref.watch(backendApiServiceProvider);
  return LeaderboardNotifier(backendApi, ref);
});
// codelingo-105
