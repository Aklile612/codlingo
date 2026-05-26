import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/app_constants.dart';

/// Service that communicates with our Python FastAPI backend.
/// The backend does the heavy lifting: GitHub analysis, recommendation
/// scoring, and quest verification — the app just displays results.
class BackendApiService {
  late final Dio _dio;
  String? _accessToken;

  BackendApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));
  }

  void setAccessToken(String token) {
    _accessToken = token;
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
}
