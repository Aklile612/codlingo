import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_providers.dart';
import '../widgets/brand_mark.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/octicons.dart';
import '../widgets/streak_ring.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated) context.go('/home');
    });

    final c = context.colors;
    final type = context.type;
    final auth = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final waiting = auth.status == AuthStatus.waitingForGitHub;
    final finishing = auth.status == AuthStatus.loading;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(children: [BrandMark(size: 34), SizedBox(width: 10), Wordmark()]),
                        const Spacer(),
                        const SizedBox(height: 24),
                        const Center(
                          child: ExcludeSemantics(
                            child: RingDial(
                              value: 0.62,
                              number: '12',
                              label: 'day streak',
                              size: 200,
                            ),
                          ),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          finishing ? 'Setting up your streak' : 'Ship something\nevery day',
                          style: type.display.copyWith(fontSize: 32),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          finishing
                              ? 'Reading your contribution graph and finding issues for you.'
                              : 'Your commits, pull requests and reviews keep a daily streak '
                                  'going. Codlingo also finds open issues you can fix next.',
                          style: type.body.copyWith(fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        if (auth.errorMessage != null && !waiting && !finishing) ...[
                          const SizedBox(height: 20),
                          InfoBanner(
                            message: auth.errorMessage!,
                            icon: Icons.error_outline_rounded,
                            isError: true,
                          ),
                        ],
                        const Spacer(),
                        const SizedBox(height: 32),
                        if (waiting) ...[
                          Text(
                            'Approve Codlingo on GitHub and you come straight back here.',
                            style: type.caption.copyWith(fontSize: 14),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          const AppButton(
                            label: 'Waiting for GitHub',
                            tone: ButtonTone.inverse,
                            onPressed: null,
                            isLoading: true,
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton(
                              onPressed: notifier.cancelSignIn,
                              child: const Text('Cancel'),
                            ),
                          ),
                        ] else ...[
                          AppButton(
                            label: 'Continue with GitHub',
                            tone: ButtonTone.inverse,
                            leading: Octicon(Octicons.markGithub, size: 20, color: c.background),
                            isLoading: finishing,
                            onPressed: finishing ? null : notifier.signInWithGitHub,
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton(
                              // The listener above moves on to Home.
                              onPressed: finishing ? null : notifier.loginAsDemo,
                              style: TextButton.styleFrom(foregroundColor: c.textSecondary),
                              child: const Text('Try it with sample data'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'Codlingo only reads from GitHub. It never pushes, comments or opens '
                          'anything for you.',
                          style: type.caption.copyWith(fontWeight: FontWeight.w500),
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
