import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_globals.dart';
import '../core/constants/app_constants.dart';
import '../data/services/backend_api_service.dart';
import '../data/services/github_api_service.dart';
import '../data/services/push_notification_service.dart';
import '../domain/entities/user_entity.dart';
import '../domain/services/gamification_service.dart';

final githubApiServiceProvider = Provider<GitHubApiService>((ref) {
  return GitHubApiService();
});

final backendApiServiceProvider = Provider<BackendApiService>((ref) {
  return BackendApiService();
});

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

enum AuthStatus { initial, unauthenticated, waitingForGitHub, loading, authenticated, error }

class AuthState {
  final AuthStatus status;
  final UserEntity? user;
  final String? errorMessage;
  final String? accessToken;

  /// True when the profile came from the on-device cache because GitHub or
  /// the backend couldn't be reached.
  final bool isOffline;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
    this.accessToken,
    this.isOffline = false,
  });

  bool get isDemo => accessToken == AuthNotifier.demoToken;
  bool get isBusy => status == AuthStatus.loading || status == AuthStatus.waitingForGitHub;

  AuthState withUser(UserEntity user) => AuthState(
    status: status,
    user: user,
    errorMessage: errorMessage,
    accessToken: accessToken,
    isOffline: isOffline,
  );
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._github, this._backend, this._storage) : super(const AuthState()) {
    _listenForOAuthRedirect();
  }

  static const String demoToken = 'demo_token';

  final GitHubApiService _github;
  final BackendApiService _backend;
  final FlutterSecureStorage _storage;

  StreamSubscription<Uri>? _linkSubscription;
  StreamSubscription<String>? _pushTokenSubscription;
  PushNotificationService? _push;
  bool _exchangingCode = false;

  @override
  void dispose() {
    _linkSubscription?.cancel();
    _pushTokenSubscription?.cancel();
    _push?.dispose();
    super.dispose();
  }

  // ── Start-up ─────────────────────────────────────────────

  /// Restores a saved session, if there is one.
  Future<void> checkAuthStatus() async {
    final token = await _storage.read(key: AppConstants.keyGithubToken);
    if (token == null || token.isEmpty) {
      // Don't clobber a sign-in that a cold-start redirect already kicked off.
      if (!_exchangingCode) state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    try {
      final user = await _loadUser(token);
      state = AuthState(status: AuthStatus.authenticated, user: user, accessToken: token);
      unawaited(_registerPushIfEnabled());
    } catch (error) {
      if (_isUnauthorized(error)) {
        await _clearSession();
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Your GitHub sign-in expired. Sign in again to keep your streak synced.',
        );
        return;
      }
      final cached = await _readCachedUser();
      if (cached != null) {
        _github.setAccessToken(token);
        _backend.setAccessToken(token);
        state = AuthState(
          status: AuthStatus.authenticated,
          user: cached,
          accessToken: token,
          isOffline: true,
        );
      } else {
        state = AuthState(
          status: AuthStatus.error,
          errorMessage: "Couldn't load your GitHub profile. Check your connection and try again.",
          accessToken: token,
        );
      }
    }
  }

  /// Reloads the profile and contribution graph without leaving the screen.
  Future<void> refreshProfile() async {
    final token = state.accessToken;
    if (token == null || state.isDemo) return;
    try {
      final user = await _loadUser(token, keepWeeklyXp: state.user?.weeklyXp);
      state = AuthState(status: AuthStatus.authenticated, user: user, accessToken: token);
    } catch (error) {
      if (_isUnauthorized(error)) {
        await logout(
          message: 'Your GitHub sign-in expired. Sign in again to keep your streak synced.',
        );
      }
      // Otherwise keep what we have; the caller shows its own notice.
    }
  }

  // ── GitHub OAuth ─────────────────────────────────────────

  Future<void> signInWithGitHub() async {
    final oauthState = _randomState();
    await _storage.write(key: AppConstants.keyOAuthState, value: oauthState);

    final authorizeUrl = Uri.https('github.com', '/login/oauth/authorize', {
      'client_id': AppConstants.githubClientId,
      'redirect_uri': AppConstants.githubRedirectUri,
      'scope': AppConstants.githubScopes.join(' '),
      'state': oauthState,
      'allow_signup': 'true',
    });

    state = const AuthState(status: AuthStatus.waitingForGitHub);
    try {
      final opened = await launchUrl(authorizeUrl, mode: LaunchMode.externalApplication);
      if (!opened) throw StateError('no browser');
    } catch (_) {
      state = const AuthState(
        status: AuthStatus.error,
        errorMessage: "Couldn't open a browser for GitHub sign-in.",
      );
    }
  }

  /// The user came back from the browser without finishing.
  void cancelSignIn() {
    if (state.status == AuthStatus.waitingForGitHub) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  void _listenForOAuthRedirect() {
    try {
      _linkSubscription = AppLinks().uriLinkStream.listen((uri) {
        if (uri.scheme != 'codlingo' || uri.host != 'callback') return;
        final error = uri.queryParameters['error'];
        final code = uri.queryParameters['code'];
        if (error != null) {
          state = AuthState(
            status: AuthStatus.error,
            errorMessage:
                error == 'access_denied'
                    ? 'GitHub sign-in was cancelled.'
                    : 'GitHub sign-in failed ($error).',
          );
        } else if (code != null) {
          _completeGitHubSignIn(code, uri.queryParameters['state']);
        }
      }, onError: (Object error) => debugPrint('Deep link error: $error'));
    } catch (error) {
      debugPrint('Deep links unavailable: $error');
    }
  }

  Future<void> _completeGitHubSignIn(String code, String? returnedState) async {
    if (_exchangingCode) return;
    _exchangingCode = true;
    try {
      final expected = await _storage.read(key: AppConstants.keyOAuthState);
      await _storage.delete(key: AppConstants.keyOAuthState);
      if (expected == null || expected != returnedState) {
        state = const AuthState(
          status: AuthStatus.error,
          errorMessage:
              "That sign-in link didn't start on this device. Tap Continue with GitHub to try again.",
        );
        return;
      }

      state = const AuthState(status: AuthStatus.loading);
      final response = await _backend.exchangeGitHubCode(code);
      final token = response['access_token'];
      if (token is! String || token.isEmpty) {
        throw StateError('The server finished sign-in but sent no token.');
      }
      await _storage.write(key: AppConstants.keyGithubToken, value: token);

      final serverUser =
          response['user'] is Map ? Map<String, dynamic>.from(response['user'] as Map) : null;
      final user = await _loadUser(token, serverUser: serverUser);
      state = AuthState(status: AuthStatus.authenticated, user: user, accessToken: token);

      unawaited(_afterFirstSignIn());
    } catch (error) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage: BackendApiService.describeError(error),
      );
    } finally {
      _exchangingCode = false;
    }
  }

  Future<void> _afterFirstSignIn() async {
    try {
      await _backend.syncProfile();
    } catch (error) {
      debugPrint('Background sync request failed: $error');
    }
    await _registerPushIfEnabled();
  }

  // ── Profile ──────────────────────────────────────────────

  Future<UserEntity> _loadUser(
    String token, {
    Map<String, dynamic>? serverUser,
    int? keepWeeklyXp,
  }) async {
    _github.setAccessToken(token);
    _backend.setAccessToken(token);

    var server = serverUser;
    if (server == null) {
      try {
        final response = await _backend.loginWithGithubToken(token);
        if (response['user'] is Map) {
          server = Map<String, dynamic>.from(response['user'] as Map);
        }
      } catch (error) {
        // The backend is down or unreachable; GitHub data still works.
        debugPrint('Backend sign-in skipped: $error');
      }
    }

    final profile = await _github.fetchUserProfile();
    final username = (profile['login'] ?? '').toString();
    final contributions = await _github.fetchContributions(username);
    final counts = _github.extractContributionCounts(contributions);
    final now = DateTime.now();
    final trackingStart = await _trackingStart(server);
    final cached = await _readCachedUser();

    final serverXp = server?['xp'];
    final xp = serverXp is num ? serverXp.toInt() : (cached?.xp ?? 0);

    final user = UserEntity(
      id: '${profile['id']}',
      githubUsername: username,
      displayName: (profile['name'] ?? '').toString(),
      avatarUrl: (profile['avatar_url'] ?? '').toString(),
      email: (profile['email'] ?? '').toString(),
      xp: xp,
      level: GamificationService.levelFor(xp),
      currentStreak: GamificationService.currentStreak(counts, now),
      longestStreak: GamificationService.longestStreak(counts),
      hearts: GamificationService.computeHearts(counts, since: trackingStart, now: now),
      totalContributions: _github.totalFrom(contributions, 'totalContributions'),
      totalCommits: _github.totalFrom(contributions, 'totalCommitContributions'),
      totalPRs: _github.totalFrom(contributions, 'totalPullRequestContributions'),
      totalReviews: _github.totalFrom(contributions, 'totalPullRequestReviewContributions'),
      totalIssues: _github.totalFrom(contributions, 'totalIssueContributions'),
      leagueTier: GamificationService.leagueTier(xp),
      weeklyXp: keepWeeklyXp ?? cached?.weeklyXp ?? 0,
      lastActiveDate: GamificationService.lastActiveDay(counts),
      createdAt: trackingStart,
      contributionCounts: counts,
    );

    await _cacheUser(user);
    return user;
  }

  /// Called by the quest provider after the backend reports XP.
  void applyProgress({int? totalXp, int? weeklyXp}) {
    final user = state.user;
    if (user == null) return;
    final xp = totalXp ?? user.xp;
    final updated = user.copyWith(
      xp: xp,
      level: GamificationService.levelFor(xp),
      leagueTier: GamificationService.leagueTier(xp),
      weeklyXp: weeklyXp ?? user.weeklyXp,
    );
    state = state.withUser(updated);
    if (!state.isDemo) unawaited(_cacheUser(updated));
  }

  Future<DateTime> _trackingStart(Map<String, dynamic>? server) async {
    final fromServer = DateTime.tryParse('${server?['created_at']}');
    if (fromServer != null) return fromServer.toLocal();

    final stored = DateTime.tryParse(await _storage.read(key: AppConstants.keyTrackingStart) ?? '');
    if (stored != null) return stored;

    final now = DateTime.now();
    await _storage.write(key: AppConstants.keyTrackingStart, value: now.toIso8601String());
    return now;
  }

  Future<void> _cacheUser(UserEntity user) async {
    try {
      await _storage.write(key: AppConstants.keyCachedUser, value: jsonEncode(user.toMap()));
    } catch (error) {
      debugPrint('Could not cache profile: $error');
    }
  }

  Future<UserEntity?> _readCachedUser() async {
    try {
      final raw = await _storage.read(key: AppConstants.keyCachedUser);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? UserEntity.fromMap(Map<String, dynamic>.from(decoded)) : null;
    } catch (_) {
      return null;
    }
  }

  // ── Push notifications ───────────────────────────────────

  Future<bool> _notificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyNotificationsEnabled) ?? true;
  }

  Future<void> _registerPushIfEnabled() async {
    if (state.isDemo || !await _notificationsEnabled()) return;
    await enablePush();
  }

  /// Asks for permission and sends the device token to the backend.
  /// Returns false if the user declined or push isn't available.
  Future<bool> enablePush() async {
    try {
      _push ??= PushNotificationService(
        onForegroundMessage:
            (title, body) => AppGlobals.showMessage(body.isEmpty ? title : '$title  $body'),
        onOpenRoute: (route) => AppGlobals.openRoute?.call(route),
      );
      final token = await _push!.initialize();
      if (token == null) return false;
      await _backend.uploadDeviceToken(token);

      await _pushTokenSubscription?.cancel();
      _pushTokenSubscription = _push!.onTokenRefresh.listen((fresh) async {
        try {
          await _backend.uploadDeviceToken(fresh);
        } catch (error) {
          debugPrint('Could not upload refreshed push token: $error');
        }
      });
      return true;
    } catch (error) {
      debugPrint('Push registration failed: $error');
      return false;
    }
  }

  Future<void> disablePush() async {
    await _pushTokenSubscription?.cancel();
    _pushTokenSubscription = null;
    try {
      await _backend.unregisterDeviceToken();
    } catch (error) {
      debugPrint('Could not unregister push token: $error');
    }
    try {
      await _push?.deleteToken();
    } catch (_) {}
  }

  // ── Sign out ─────────────────────────────────────────────

  Future<void> logout({String? message}) async {
    if (!state.isDemo) await disablePush();
    await _clearSession();
    state = AuthState(status: AuthStatus.unauthenticated, errorMessage: message);
  }

  Future<void> _clearSession() async {
    for (final key in [
      AppConstants.keyGithubToken,
      AppConstants.keyCachedUser,
      AppConstants.keyOAuthState,
    ]) {
      await _storage.delete(key: key);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyStartedIssue);
    await prefs.remove(AppConstants.keySkippedIssues);
    _github.clearAccessToken();
    _backend.clearAccessToken();
  }

  // ── Demo ─────────────────────────────────────────────────

  /// A look around with sample data; nothing is sent anywhere.
  Future<void> loginAsDemo() async {
    final now = DateTime.now();
    final counts = <String, int>{};
    for (var i = 0; i < 365; i++) {
      final day = DateTime(now.year, now.month, now.day - i);
      final weekend = day.weekday >= DateTime.saturday;
      final count =
          i < 9
              ? (i == 0 ? 0 : 2 + i % 4)
              : (i % 11 == 0 || (weekend && i % 3 != 0) ? 0 : (i * 7) % 9);
      counts[GamificationService.dateKey(day)] = count;
    }
    const xp = 1340;
    final user = UserEntity(
      id: 'demo',
      githubUsername: 'sample-dev',
      displayName: 'Sample Developer',
      xp: xp,
      level: GamificationService.levelFor(xp),
      currentStreak: GamificationService.currentStreak(counts, now),
      longestStreak: GamificationService.longestStreak(counts),
      hearts: 4,
      totalContributions: counts.values.fold(0, (sum, n) => sum + n),
      totalCommits: 612,
      totalPRs: 74,
      totalReviews: 58,
      totalIssues: 31,
      leagueTier: GamificationService.leagueTier(xp),
      weeklyXp: 140,
      lastActiveDate: GamificationService.lastActiveDay(counts),
      createdAt: now.subtract(const Duration(days: 90)),
      contributionCounts: counts,
    );
    state = AuthState(status: AuthStatus.authenticated, user: user, accessToken: demoToken);
  }

  // ── Helpers ──────────────────────────────────────────────

  static bool _isUnauthorized(Object error) =>
      error is DioException && error.response?.statusCode == 401;

  static String _randomState() {
    final random = Random.secure();
    final bytes = List<int>.generate(24, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    ref.watch(githubApiServiceProvider),
    ref.watch(backendApiServiceProvider),
    ref.watch(secureStorageProvider),
  );
});

final currentUserProvider = Provider<UserEntity?>((ref) {
  return ref.watch(authProvider).user;
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authProvider).status == AuthStatus.authenticated;
});
