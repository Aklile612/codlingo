import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../data/services/github_api_service.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/services/gamification_service.dart';

// GitHub API Service Provider
final githubApiServiceProvider = Provider<GitHubApiService>((ref) {
  return GitHubApiService();
});

// Secure Storage Provider
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

// Auth State
enum AuthStatus { initial, unauthenticated, authenticated, loading, error }

class AuthState {
  final AuthStatus status;
  final UserEntity? user;
  final String? errorMessage;
  final String? accessToken;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
    this.accessToken,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserEntity? user,
    String? errorMessage,
    String? accessToken,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage ?? this.errorMessage,
      accessToken: accessToken ?? this.accessToken,
    );
  }
}

// Auth Notifier
class AuthNotifier extends StateNotifier<AuthState> {
  final GitHubApiService _githubApi;
  final FlutterSecureStorage _storage;

  AuthNotifier(this._githubApi, this._storage) : super(const AuthState());

  /// Check if user is already authenticated
  Future<void> checkAuthStatus() async {
    state = state.copyWith(status: AuthStatus.loading);

    try {
      final token = await _storage.read(key: 'github_token');
      if (token != null && token.isNotEmpty) {
        _githubApi.setAccessToken(token);
        final profile = await _githubApi.fetchUserProfile();
        final contributions = await _githubApi.fetchContributions(
          profile['login'] as String,
        );

        final contributionDates =
            _githubApi.extractContributionDates(contributions);
        final currentStreak =
            GamificationService.calculateStreak(contributionDates);
        final longestStreak =
            GamificationService.calculateLongestStreak(contributionDates);

        // Load saved XP/hearts from storage
        final savedXp = int.tryParse(
                await _storage.read(key: 'user_xp') ?? '0') ?? 0;
        final savedHearts = int.tryParse(
                await _storage.read(key: 'user_hearts') ?? '5') ?? 5;
        final savedLevel = int.tryParse(
                await _storage.read(key: 'user_level') ?? '1') ?? 1;

        final user = UserEntity(
          id: profile['id'].toString(),
          githubUsername: profile['login'] as String,
          displayName: (profile['name'] as String?) ?? profile['login'] as String,
          avatarUrl: profile['avatar_url'] as String? ?? '',
          email: (profile['email'] as String?) ?? '',
          xp: savedXp,
          level: savedLevel,
          currentStreak: currentStreak,
          longestStreak: longestStreak,
          hearts: savedHearts,
          totalContributions:
              contributions['contributionCalendar']['totalContributions'] as int? ?? 0,
          totalCommits:
              contributions['totalCommitContributions'] as int? ?? 0,
          totalPRs:
              contributions['totalPullRequestContributions'] as int? ?? 0,
          totalReviews:
              contributions['totalPullRequestReviewContributions'] as int? ?? 0,
          totalIssues:
              contributions['totalIssueContributions'] as int? ?? 0,
          leagueTier: GamificationService.getLeagueTier(savedXp),
          lastActiveDate: DateTime.now(),
          createdAt: DateTime.now(),
        );

        state = AuthState(
          status: AuthStatus.authenticated,
          user: user,
          accessToken: token,
        );
      } else {
        state = state.copyWith(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  /// Login with GitHub OAuth code
  Future<void> loginWithGitHub(String code) async {
    state = state.copyWith(status: AuthStatus.loading);

    try {
      final token = await _githubApi.exchangeCodeForToken(code);
      await _storage.write(key: 'github_token', value: token);

      final profile = await _githubApi.fetchUserProfile();
      final contributions = await _githubApi.fetchContributions(
        profile['login'] as String,
      );

      final contributionDates =
          _githubApi.extractContributionDates(contributions);

      final user = UserEntity(
        id: profile['id'].toString(),
        githubUsername: profile['login'] as String,
        displayName: (profile['name'] as String?) ?? profile['login'] as String,
        avatarUrl: profile['avatar_url'] as String? ?? '',
        email: (profile['email'] as String?) ?? '',
        currentStreak: GamificationService.calculateStreak(contributionDates),
        longestStreak:
            GamificationService.calculateLongestStreak(contributionDates),
        totalContributions:
            contributions['contributionCalendar']['totalContributions'] as int? ?? 0,
        totalCommits:
            contributions['totalCommitContributions'] as int? ?? 0,
        totalPRs:
            contributions['totalPullRequestContributions'] as int? ?? 0,
        totalReviews:
            contributions['totalPullRequestReviewContributions'] as int? ?? 0,
        totalIssues:
            contributions['totalIssueContributions'] as int? ?? 0,
        lastActiveDate: DateTime.now(),
        createdAt: DateTime.now(),
      );

      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        accessToken: token,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Login failed: ${e.toString()}',
      );
    }
  }

  /// Update user stats after quest completion
  void updateUserStats({int? xpGain, int? heartsChange}) {
    if (state.user == null) return;

    final currentUser = state.user!;
    final newXp = currentUser.xp + (xpGain ?? 0);
    final newHearts =
        (currentUser.hearts + (heartsChange ?? 0)).clamp(0, currentUser.maxHearts);
    final newLevel = GamificationService.calculateLevel(newXp);

    final updatedUser = currentUser.copyWith(
      xp: newXp,
      hearts: newHearts,
      level: newLevel,
      leagueTier: GamificationService.getLeagueTier(newXp),
      weeklyXp: currentUser.weeklyXp + (xpGain ?? 0),
    );

    state = state.copyWith(user: updatedUser);

    // Persist
    _storage.write(key: 'user_xp', value: newXp.toString());
    _storage.write(key: 'user_hearts', value: newHearts.toString());
    _storage.write(key: 'user_level', value: newLevel.toString());
  }

  /// Logout
  Future<void> logout() async {
    await _storage.delete(key: 'github_token');
    await _storage.delete(key: 'user_xp');
    await _storage.delete(key: 'user_hearts');
    await _storage.delete(key: 'user_level');
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Demo login (for testing without GitHub OAuth)
  Future<void> loginAsDemo() async {
    state = state.copyWith(status: AuthStatus.loading);

    await Future.delayed(const Duration(milliseconds: 800));

    final user = UserEntity(
      id: 'demo_user',
      githubUsername: 'codlingo_demo',
      displayName: 'Demo Developer',
      avatarUrl: '',
      email: 'demo@codlingo.dev',
      xp: 1250,
      level: 13,
      currentStreak: 7,
      longestStreak: 23,
      hearts: 4,
      totalContributions: 847,
      totalCommits: 623,
      totalPRs: 89,
      totalIssues: 45,
      totalReviews: 90,
      leagueTier: 'Silver',
      weeklyXp: 320,
      lastActiveDate: DateTime.now(),
      createdAt: DateTime.now().subtract(const Duration(days: 90)),
    );

    state = AuthState(
      status: AuthStatus.authenticated,
      user: user,
      accessToken: 'demo_token',
    );
  }
}

// Auth Provider
final authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final githubApi = ref.watch(githubApiServiceProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthNotifier(githubApi, storage);
});

// Convenience providers
final currentUserProvider = Provider<UserEntity?>((ref) {
  return ref.watch(authProvider).user;
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authProvider).status == AuthStatus.authenticated;
});
