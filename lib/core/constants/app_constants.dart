class AppConstants {
  AppConstants._();

  // GitHub OAuth
  static const String githubClientId = 'Ov23li73kAVDrY1srV1x';
  static const String githubClientSecret = '745fa5db2e1054d8758f025fd5efb949e8392b30';
  static const String githubRedirectUri = 'codlingo://callback';
  static const String githubAuthUrl = 'https://github.com/login/oauth/authorize';
  static const String githubTokenUrl = 'https://github.com/login/oauth/access_token';
  static const String githubApiBaseUrl = 'https://api.github.com';
  static const String githubGraphqlUrl = 'https://api.github.com/graphql';
  static const List<String> githubScopes = ['read:user', 'repo', 'read:org'];

  // Codelingo Backend Integration
  // Use http://10.0.2.2:8000/api/v1 if you are using an Android Emulator
  static const String apiBaseUrl = 'http://localhost:8000/api/v1';

  // Gamification Constants
  static const int maxHearts = 5;
  static const int heartRegenMinutes = 300; 
  static const int xpPerLevel = 100;
  static const int streakFreezeMax = 3;

  // XP Rewards
  static const int xpCommit = 10;
  static const int xpPullRequest = 25;
  static const int xpCodeReview = 20;
  static const int xpIssueClosed = 15;
  static const int xpStreakBonus = 5; 
  static const int xpStreakBonusCap = 50;

  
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
