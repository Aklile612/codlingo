import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';

/// Client for the Codlingo FastAPI backend. The backend verifies quests
/// against GitHub, pays out XP, ranks the league and picks issues; the app
/// displays what it returns.
class BackendApiService {
  late final Dio _dio;

  BackendApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 60),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      ),
    );
  }

  void setAccessToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAccessToken() {
    _dio.options.headers.remove('Authorization');
  }

  static int get _tzOffsetMinutes => DateTime.now().timeZoneOffset.inMinutes;

  Map<String, dynamic> _map(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  // ── Auth ────────────────────────────────────────────────

  /// Finishes GitHub sign-in: the backend swaps the OAuth code for a token
  /// (it holds the client secret) and returns the user plus the token.
  Future<Map<String, dynamic>> exchangeGitHubCode(String code) async {
    final response = await _dio.post(
      '/auth/github/exchange',
      data: {'code': code, 'redirect_uri': AppConstants.githubRedirectUri},
    );
    return _map(response.data);
  }

  /// Signs in with a token the app already has (e.g. on app start).
  Future<Map<String, dynamic>> loginWithGithubToken(String githubToken) async {
    final response = await _dio.post('/auth/github', data: {'access_token': githubToken});
    return _map(response.data);
  }

  // ── Sync ────────────────────────────────────────────────

  Future<Map<String, dynamic>> syncProfile() async {
    final response = await _dio.post('/sync/profile');
    return _map(response.data);
  }

  Future<void> uploadDeviceToken(String fcmToken) async {
    await _dio.post('/sync/device-token', data: {'fcm_token': fcmToken});
  }

  Future<void> unregisterDeviceToken() async {
    await _dio.delete('/sync/device-token');
  }

  // ── Quests ──────────────────────────────────────────────

  Future<Map<String, dynamic>> fetchQuestBoard() async {
    final response = await _dio.get('/quests', queryParameters: {'tz_offset': _tzOffsetMinutes});
    return _map(response.data);
  }

  /// Pays out every finished quest, or only [questIds] when given.
  Future<Map<String, dynamic>> claimQuests({List<String>? questIds}) async {
    final response = await _dio.post(
      '/quests/claim',
      queryParameters: {'tz_offset': _tzOffsetMinutes},
      data: {'quest_ids': questIds},
    );
    return _map(response.data);
  }

  // ── Recommendations ─────────────────────────────────────

  Future<Map<String, dynamic>> fetchRecommendations({bool forceRefresh = false}) async {
    final response = await _dio.get(
      '/recommendations',
      queryParameters: {'force_refresh': forceRefresh},
    );
    return _map(response.data);
  }

  // ── Leaderboard ─────────────────────────────────────────

  Future<Map<String, dynamic>> fetchLeaderboard({required String period, int limit = 50}) async {
    final response = await _dio.get(
      '/leaderboard',
      queryParameters: {'period': period, 'limit': limit},
    );
    return _map(response.data);
  }

  // ── Errors ──────────────────────────────────────────────

  /// Turns a Dio failure into a sentence that says what to do next.
  static String describeError(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionError:
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return "Can't reach the Codlingo server at ${AppConstants.apiBaseUrl}. "
              'Check that the backend is running and your phone is on the same network.';
        default:
          break;
      }
      final data = error.response?.data;
      if (data is Map && data['detail'] is String) return data['detail'] as String;
      final code = error.response?.statusCode;
      if (code == 401) return 'Your GitHub sign-in expired. Sign in again.';
      if (code != null) return 'The Codlingo server answered with an error ($code). Try again.';
    }
    return 'Something went wrong: $error';
  }
}
