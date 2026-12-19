import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/notification_service.dart';
import '../../providers/auth_providers.dart';
import '../widgets/brand_mark.dart';
import '../widgets/buttons.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    await ref.read(authProvider.notifier).checkAuthStatus();
    if (!mounted) return;

    final auth = ref.read(authProvider);
    switch (auth.status) {
      case AuthStatus.authenticated:
        // Opened by tapping a reminder: go where it points.
        final route = NotificationService.instance.takeLaunchRoute();
        context.go(route != null && AppRouter.isKnown(route) ? route : '/home');
      case AuthStatus.loading:
      case AuthStatus.waitingForGitHub:
        // Opened from the GitHub redirect: the login screen shows progress.
        context.go('/login');
      case AuthStatus.error:
        // With a saved token but no connection, stay here and offer a retry.
        if (auth.accessToken == null) context.go('/login');
      case AuthStatus.initial:
      case AuthStatus.unauthenticated:
        context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final stuck = auth.status == AuthStatus.error && auth.accessToken != null;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const BrandMark(size: 72),
              const Spacer(),
              if (stuck) ...[
                Text(
                  auth.errorMessage ?? "Couldn't load your profile.",
                  style: context.type.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(label: 'Try again', onPressed: _start),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                  child: const Text('Sign in again'),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
