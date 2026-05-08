import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/app_constants.dart';

/// Service that communicates with our Python FastAPI backend.
/// The backend does the heavy lifting: GitHub analysis, recommendation
/// scoring, and quest verification — the app just displays results.
class BackendApiService {
  late final Dio _dio;

  BackendApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 60),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));
  }

  void setAccessToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  // ── Auth ────────────────────────────────────────────────

  /// Register/login with the backend using the GitHub access token.
  /// The backend validates, encrypts, and stores the token.
  Future<Map<String, dynamic>> loginWithGithubToken(String githubToken) async {
    final response = await _dio.post('/auth/github', data: {
      'access_token': githubToken,
    });
    return response.data;
  }

  // ── Sync ────────────────────────────────────────────────

  /// Tell the backend to sync GitHub data (repos, languages, contributions).
  Future<Map<String, dynamic>> syncProfile() async {
    final response = await _dio.post('/sync/profile');
    return response.data;
  }

  // ── Recommendations ─────────────────────────────────────

  /// Fetch personalized repo + issue recommendations from the AI engine.
  Future<Map<String, dynamic>> fetchRecommendations() async {
    final response = await _dio.get('/recommendations');
    return response.data;
  }

  /// Fetch deep analysis for a specific repo.
  Future<Map<String, dynamic>> fetchDeepRecommendation(
      String owner, String repo) async {
    final response = await _dio.get('/recommendations/$owner/$repo');
    return response.data;
  }

  // ── Leaderboard ─────────────────────────────────────────

  /// Fetch leaderboard users sorted by backend ranking rules.
  Future<List<Map<String, dynamic>>> fetchLeaderboard({
    required String period,
    int limit = 50,
  }) async {
    final response = await _dio.get(
      '/leaderboard',
      queryParameters: {
        'period': period,
        'limit': limit,
      },
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) {
      return const [];
    }

    final entries = data['entries'];
    if (entries is! List) {
      return const [];
    }

    return entries
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  // ── Quest Verification ──────────────────────────────────

  /// Ask the backend to verify a quest completion against real GitHub data.
  Future<Map<String, dynamic>> verifyQuestCompletion({
    required String questId,
    required String questType,
  }) async {
    final response = await _dio.post('/quest/complete', data: {
      'quest_id': questId,
      'quest_type': questType,
    });
    return response.data;
  }

  // ── Push Notifications ──────────────────────────────────

  /// Upload FCM device token to backend for push notification targeting.
  Future<void> uploadDeviceToken(String fcmToken) async {
    try {
      await _dio.post('/sync/device-token', data: {
        'fcm_token': fcmToken,
      });
      debugPrint('✅ FCM token uploaded to backend');
    } catch (e) {
      debugPrint('⚠️ Failed to upload FCM token: $e');
    }
  }
}
// codelingo-114
