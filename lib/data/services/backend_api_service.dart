import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';

/// Client for the Codlingo FastAPI backend. The backend verifies quests
/// against GitHub, pays out XP, ranks the league and picks issues; the app
/// displays what it returns.
class BackendApiService {
  late final Dio _dio;

  /// How long [wakeUp] keeps trying before it gives up.
  final Duration wakeUpBudget;

  /// The pause between [wakeUp] attempts.
  final Duration wakeUpPause;

  Future<bool>? _waking;

  BackendApiService({
    Dio? dio,
    this.wakeUpBudget = const Duration(seconds: 90),
    this.wakeUpPause = const Duration(seconds: 3),
  }) {
    _dio =
        dio ??
        Dio(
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

  // ── Waking the server ───────────────────────────────────

  /// The server's health check, beside the API: `https://host/health` for
  /// `https://host/api/v1`.
  static Uri healthUri(String apiBaseUrl) {
    final base = Uri.parse(apiBaseUrl);
    return Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: '/health',
    );
  }

  /// Asks the server's health check until it answers, for up to [wakeUpBudget].
  ///
  /// Free hosting plans (EthioDeploy's sleeps after 30 idle minutes) start the
  /// server on the first request, and that request can time out. Calls made
  /// while one is running share it. Returns whether the server answered.
  Future<bool> wakeUp() =>
      _waking ??= _pingUntilAwake().whenComplete(() {
        _waking = null;
      });

  /// Connection failures in a row after which [wakeUp] stops early. A server
  /// that is starting answers slowly or with an error status; failing to
  /// connect at all means the phone can't reach it, and waiting won't help.
  static const maxConnectFailures = 2;

  Future<bool> _pingUntilAwake() async {
    final giveUpAt = DateTime.now().add(wakeUpBudget);
    final health = healthUri(_dio.options.baseUrl);
    var connectFailures = 0;
    while (true) {
      try {
        await _dio.getUri<dynamic>(health);
        return true;
      } on DioException catch (error) {
        // Asleep or starting: try again until the budget runs out.
        connectFailures = _neverReachedServer(error) ? connectFailures + 1 : 0;
        if (connectFailures >= maxConnectFailures) return false;
      }
      if (!DateTime.now().add(wakeUpPause).isBefore(giveUpAt)) return false;
      await Future<void>.delayed(wakeUpPause);
    }
  }

  // ── Auth ────────────────────────────────────────────────

  /// Finishes GitHub sign-in: the backend swaps the OAuth code for a token
  /// (it holds the client secret) and returns the user plus the token.
  ///
  /// GitHub accepts a code only once, so the server has to be awake before the
  /// code goes out, and the request is repeated only if it never reached it.
  Future<Map<String, dynamic>> exchangeGitHubCode(String code) async {
    await wakeUp();
    Future<Response<dynamic>> send() => _dio.post(
      '/auth/github/exchange',
      data: {'code': code, 'redirect_uri': AppConstants.githubRedirectUri},
    );
    try {
      return _map((await send()).data);
    } on DioException catch (error) {
      if (!_neverReachedServer(error)) rethrow;
      await wakeUp();
      return _map((await send()).data);
    }
  }

  static bool _neverReachedServer(DioException error) =>
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout;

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

  /// Turns a Dio failure into a sentence that says what to do next. The
  /// failed request may have gone to GitHub or to the Codlingo server.
  static String describeError(Object error, {String apiBaseUrl = AppConstants.apiBaseUrl}) {
    if (error is DioException) {
      final host = error.requestOptions.uri.host;
      final github = host == 'github.com' || host.endsWith('.github.com');
      switch (error.type) {
        case DioExceptionType.connectionError:
        case DioExceptionType.connectionTimeout:
          if (github) return "Can't reach GitHub. Check your internet connection and try again.";
          if (isLocalNetworkAddress(Uri.parse(apiBaseUrl).host)) {
            return "Can't reach the Codlingo server at $apiBaseUrl. "
                'Check that the backend is running and your phone is on the same network.';
          }
          return "Can't reach the Codlingo server. Check your internet connection and try again.";
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          if (github) return 'GitHub took too long to answer. Try again in a moment.';
          return 'The Codlingo server took too long to answer. '
              'It may have been starting up, so try again in a moment.';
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

  /// Whether [host] only works on the same network: a development backend on
  /// a laptop, as opposed to a hosted one.
  static bool isLocalNetworkAddress(String host) {
    if (host == 'localhost' || host.endsWith('.local')) return true;
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((part) => part == null)) return false;
    final a = parts[0]!, b = parts[1]!;
    return a == 10 ||
        a == 127 ||
        (a == 192 && b == 168) ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 169 && b == 254);
  }
}
