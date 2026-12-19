import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/screens/home_screen.dart';
import '../../presentation/screens/leaderboard_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/main_shell.dart';
import '../../presentation/screens/profile_screen.dart';
import '../../presentation/screens/quests_screen.dart';
import '../../presentation/screens/settings_screen.dart';
import '../../presentation/screens/splash_screen.dart';
import '../../presentation/widgets/buttons.dart';
import '../theme/app_theme.dart';

class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
    debugLabel: 'root',
  );
  static final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(
    debugLabel: 'shell',
  );

  static const _knownPaths = {
    '/splash',
    '/login',
    '/home',
    '/quests',
    '/leaderboard',
    '/profile',
    '/settings',
  };

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    redirect: (context, state) {
      // The OAuth redirect (codlingo://callback?code=...) is handled by the
      // auth provider through app_links. If the router ever sees it, show the
      // login screen, which displays the sign-in progress.
      final uri = state.uri;
      if (uri.host == 'callback' ||
          uri.path.contains('callback') ||
          uri.queryParameters.containsKey('code')) {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) => const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/quests',
            pageBuilder: (context, state) => const NoTransitionPage(child: QuestsScreen()),
          ),
          GoRoute(
            path: '/leaderboard',
            pageBuilder: (context, state) => const NoTransitionPage(child: LeaderboardScreen()),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => const NoTransitionPage(child: ProfileScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
    errorBuilder:
        (context, state) => Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("That page doesn't exist.", style: context.type.title),
                  const SizedBox(height: 8),
                  Text(
                    'The link may be from an older version of Codlingo.',
                    style: context.type.body,
                  ),
                  const SizedBox(height: 24),
                  AppButton(label: 'Go home', onPressed: () => context.go('/splash')),
                ],
              ),
            ),
          ),
        ),
  );

  /// Opens a route that came from outside, such as a tapped notification.
  static void open(String route) {
    if (isKnown(route)) router.go(route);
  }

  static bool isKnown(String route) => _knownPaths.contains(Uri.tryParse(route)?.path ?? '');
}
