import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_providers.dart';
import '../widgets/brand_mark.dart';
import '../widgets/chunky_button.dart';
import '../widgets/octicons.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated) context.go('/home');
    });

    final auth = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final waiting = auth.status == AuthStatus.waitingForGitHub;
    final finishing = auth.status == AuthStatus.loading;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 44),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            BrandMark(size: 44),
                            SizedBox(width: 12),
                            Wordmark(fontSize: 26),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          finishing
                              ? 'Setting up your streak…'
                              : 'Sign in with GitHub to start your streak.',
                          style: AppText.display,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          finishing
                              ? 'Reading your contribution graph and finding issues for you.'
                              : 'Codlingo counts the commits, pull requests, reviews and fixed '
                                  'issues you already make, and turns them into XP, streaks and '
                                  'a weekly league.',
                          style: AppText.body.copyWith(fontSize: 16),
                        ),
                        if (auth.errorMessage != null && !waiting && !finishing) ...[
                          const SizedBox(height: 20),
                          _ErrorBox(message: auth.errorMessage!),
                        ],
                        const Spacer(),
                        const SizedBox(height: 32),
                        if (waiting) ...[
                          Text(
                            'Finish signing in on GitHub. You come straight back here when you approve.',
                            style: AppText.caption,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          const ChunkyButton(
                            label: 'Waiting for GitHub',
                            onPressed: null,
                            isLoading: true,
                          ),
                          Center(
                            child: TextButton(
                              onPressed: notifier.cancelSignIn,
                              child: const Text('Cancel'),
                            ),
                          ),
                        ] else ...[
                          ChunkyButton(
                            label: 'Continue with GitHub',
                            color: AppColors.textPrimary,
                            foreground: AppColors.ink,
                            leading: const Octicon(
                              Octicons.markGithub,
                              size: 22,
                              color: AppColors.ink,
                            ),
                            isLoading: finishing,
                            onPressed: finishing ? null : notifier.signInWithGitHub,
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: TextButton(
                              // The listener above moves on to Home.
                              onPressed: finishing ? null : notifier.loginAsDemo,
                              child: const Text('Look around with sample data'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'Read-only. Codlingo never pushes, comments or opens anything for you.',
                          style: AppText.small,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.heart.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.heart.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.heart, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: AppText.caption.copyWith(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}
