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

  // ── Game rules ────────────────────────────────────────────
  // XP and quest targets are decided by the backend (quest_catalog.py); the
  // app's local catalog mirrors it for offline display only.
  static const int xpPerLevel = 100;

  // ── Reminders ─────────────────────────────────────────────
  static const int defaultReminderMinutes = 20 * 60; // 8:00 PM local time

  // ── Local storage keys ────────────────────────────────────
  static const String keyGithubToken = 'github_token';
  static const String keyOAuthState = 'oauth_state';
  static const String keyCachedUser = 'cached_user';
  static const String keyRemindersEnabled = 'reminders_enabled';
  static const String keyReminderMinutes = 'reminder_minutes';
  static const String keyAskedNotifications = 'asked_notifications';
  static const String keySkippedIssues = 'skipped_issues';
  static const String keyStartedIssue = 'started_issue';
}
