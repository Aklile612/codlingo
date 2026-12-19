class AppConstants {
  AppConstants._();

  // ── GitHub OAuth ──────────────────────────────────────────
  // The client ID is public by design. The client secret is not, so it lives
  // only in backend/.env and the code-for-token exchange happens there.
  static const String githubClientId = String.fromEnvironment(
    'GITHUB_CLIENT_ID',
    defaultValue: 'Ov23li73kAVDrY1srV1x',
  );
  static const String githubRedirectUri = 'codlingo://callback';
  static const String githubApiBaseUrl = 'https://api.github.com';
  static const String githubGraphqlUrl = 'https://api.github.com/graphql';
  static const List<String> githubScopes = ['read:user', 'repo'];

  // ── Backend ───────────────────────────────────────────────
  // Point at your machine with:
  //   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api/v1
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.251.67.76:8000/api/v1',
  );

  // ── Gamification ──────────────────────────────────────────
  // XP and quest targets are decided by the backend (quest_catalog.py); the
  // app's local catalog mirrors it for offline display only.
  static const int maxHearts = 5;
  static const int xpPerLevel = 100;

  static const String leagueBronze = 'Bronze';
  static const String leagueSilver = 'Silver';
  static const String leagueGold = 'Gold';
  static const String leagueDiamond = 'Diamond';

  // League thresholds in total XP, matching backend/app/routers/leaderboard.py.
  static const int silverXp = 500;
  static const int goldXp = 2000;
  static const int diamondXp = 5000;

  // The backend sends the evening reminder at this UTC hour (celery_app.py).
  static const int reminderHourUtc = 20;

  // ── Local storage keys ────────────────────────────────────
  static const String keyGithubToken = 'github_token';
  static const String keyOAuthState = 'oauth_state';
  static const String keyCachedUser = 'cached_user';
  static const String keyTrackingStart = 'tracking_start';
  static const String keyNotificationsEnabled = 'notifications_enabled';
  static const String keySeenOnboarding = 'seen_onboarding';
  static const String keySkippedIssues = 'skipped_issues';
  static const String keyStartedIssue = 'started_issue';
}
