import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_providers.dart';
import '../widgets/brand_mark.dart';
import '../widgets/chunky_button.dart';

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
    final prefs = await SharedPreferences.getInstance();
    final seenOnboarding = prefs.getBool(AppConstants.keySeenOnboarding) ?? false;

    await Future.wait([
      ref.read(authProvider.notifier).checkAuthStatus(),
      // Long enough to read the mark, short enough not to annoy.
      Future<void>.delayed(const Duration(milliseconds: 600)),
    ]);
    if (!mounted) return;

    final auth = ref.read(authProvider);
    switch (auth.status) {
      case AuthStatus.authenticated:
        context.go('/home');
      case AuthStatus.loading:
      case AuthStatus.waitingForGitHub:
        // Opened from the GitHub redirect: the login screen shows progress.
        context.go('/login');
      case AuthStatus.error:
        // With a saved token but no connection, stay here and offer a retry.
        if (auth.accessToken == null) context.go('/login');
      case AuthStatus.initial:
      case AuthStatus.unauthenticated:
        context.go(seenOnboarding ? '/login' : '/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final stuck = auth.status == AuthStatus.error && auth.accessToken != null;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              const BrandMark(size: 88),
              const SizedBox(height: 18),
              const Wordmark(fontSize: 34),
              const Spacer(),
              if (stuck) ...[
                Text(
                  auth.errorMessage ?? "Couldn't load your profile.",
                  style: AppText.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ChunkyButton(label: 'Try again', onPressed: _start),
                TextButton(
                  onPressed: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                  child: const Text('Sign in again'),
                ),
              ] else
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.flame),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
