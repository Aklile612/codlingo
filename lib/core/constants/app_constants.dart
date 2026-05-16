class AppConstants {
  AppConstants._();

  // GitHub OAuth
  static const String githubClientId = 'YOUR_GITHUB_CLIENT_ID';
  static const String githubClientSecret = 'YOUR_GITHUB_CLIENT_SECRET';
  static const String githubRedirectUri = 'codlingo://callback';
  static const String githubAuthUrl = 'https://github.com/login/oauth/authorize';
  static const String githubTokenUrl = 'https://github.com/login/oauth/access_token';
  static const String githubApiBaseUrl = 'https://api.github.com';
  static const String githubGraphqlUrl = 'https://api.github.com/graphql';
  static const List<String> githubScopes = ['read:user', 'repo', 'read:org'];

  // Gamification Constants
  static const int maxHearts = 5;
  static const int heartRegenMinutes = 300; // 5 hours per heart
  static const int xpPerLevel = 100;
  static const int streakFreezeMax = 3;

  // XP Rewards
  static const int xpCommit = 10;
  static const int xpPullRequest = 25;
  static const int xpCodeReview = 20;
  static const int xpIssueClosed = 15;
  static const int xpStreakBonus = 5; // bonus per streak day (capped)
  static const int xpStreakBonusCap = 50;

  // Quest Types
  static const String questCommit = 'commit';
  static const String questPullRequest = 'pull_request';
  static const String questCodeReview = 'code_review';
  static const String questIssueFix = 'issue_fix';

  // League Tiers
  static const String leagueBronze = 'Bronze';
  static const String leagueSilver = 'Silver';
  static const String leagueGold = 'Gold';
  static const String leagueDiamond = 'Diamond';

  // Cache Durations
  static const int githubSyncIntervalMinutes = 30;
  static const int leaderboardRefreshMinutes = 15;

  // Animation Durations
  static const int animationFast = 200;
  static const int animationNormal = 350;
  static const int animationSlow = 600;
  static const int animationVerySlow = 1000;
}
