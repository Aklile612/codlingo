import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/entities/league_entry_entity.dart';

// Leaderboard State
class LeaderboardState {
  final List<LeagueEntryEntity> entries;
  final bool isLoading;
  final String selectedPeriod; // 'weekly' or 'monthly'

  const LeaderboardState({
    this.entries = const [],
    this.isLoading = false,
    this.selectedPeriod = 'weekly',
  });

  LeaderboardState copyWith({
    List<LeagueEntryEntity>? entries,
    bool? isLoading,
    String? selectedPeriod,
  }) {
    return LeaderboardState(
      entries: entries ?? this.entries,
      isLoading: isLoading ?? this.isLoading,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
    );
  }
}

class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  LeaderboardNotifier() : super(const LeaderboardState()) {
    _loadDemoLeaderboard();
  }

  void _loadDemoLeaderboard() {
    final demoEntries = [
      const LeagueEntryEntity(
        userId: '1',
        username: 'sarah_codes',
        avatarUrl: '',
        weeklyXp: 890,
        rank: 1,
        leagueTier: 'Gold',
        currentStreak: 45,
      ),
      const LeagueEntryEntity(
        userId: '2',
        username: 'dev_master_42',
        avatarUrl: '',
        weeklyXp: 720,
        rank: 2,
        leagueTier: 'Gold',
        currentStreak: 30,
      ),
      const LeagueEntryEntity(
        userId: '3',
        username: 'code_ninja',
        avatarUrl: '',
        weeklyXp: 650,
        rank: 3,
        leagueTier: 'Silver',
        currentStreak: 22,
      ),
      const LeagueEntryEntity(
        userId: 'demo_user',
        username: 'codlingo_demo',
        avatarUrl: '',
        weeklyXp: 320,
        rank: 4,
        leagueTier: 'Silver',
        currentStreak: 7,
      ),
      const LeagueEntryEntity(
        userId: '5',
        username: 'rust_lover',
        avatarUrl: '',
        weeklyXp: 280,
        rank: 5,
        leagueTier: 'Silver',
        currentStreak: 12,
      ),
      const LeagueEntryEntity(
        userId: '6',
        username: 'flutter_fan',
        avatarUrl: '',
        weeklyXp: 210,
        rank: 6,
        leagueTier: 'Bronze',
        currentStreak: 5,
      ),
      const LeagueEntryEntity(
        userId: '7',
        username: 'js_wizard',
        avatarUrl: '',
        weeklyXp: 180,
        rank: 7,
        leagueTier: 'Bronze',
        currentStreak: 3,
      ),
      const LeagueEntryEntity(
        userId: '8',
        username: 'python_pro',
        avatarUrl: '',
        weeklyXp: 150,
        rank: 8,
        leagueTier: 'Bronze',
        currentStreak: 8,
      ),
      const LeagueEntryEntity(
        userId: '9',
        username: 'go_getter',
        avatarUrl: '',
        weeklyXp: 120,
        rank: 9,
        leagueTier: 'Bronze',
        currentStreak: 2,
      ),
      const LeagueEntryEntity(
        userId: '10',
        username: 'swift_coder',
        avatarUrl: '',
        weeklyXp: 90,
        rank: 10,
        leagueTier: 'Bronze',
        currentStreak: 1,
      ),
    ];

    state = state.copyWith(entries: demoEntries);
  }

  void switchPeriod(String period) {
    state = state.copyWith(selectedPeriod: period);
  }

  Future<void> refreshLeaderboard() async {
    state = state.copyWith(isLoading: true);
    // In production, fetch from Firestore
    await Future.delayed(const Duration(milliseconds: 500));
    state = state.copyWith(isLoading: false);
  }
}

final leaderboardProvider =
    StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  return LeaderboardNotifier();
});
