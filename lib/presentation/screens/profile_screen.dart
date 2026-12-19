import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/user_entity.dart';
import '../../providers/auth_providers.dart';
import '../../providers/streak_providers.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/github_heatmap.dart';
import '../widgets/octicons.dart';
import '../widgets/xp_progress_bar.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isDemo = ref.watch(authProvider).isDemo;
    // Same number as Home, which counts today's quest activity too.
    final streak = ref.watch(streakStatusProvider)?.streak ?? user.currentStreak;
    final longest = streak > user.longestStreak ? streak : user.longestStreak;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(authProvider.notifier).refreshProfile(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _Header(user: user),
              const SizedBox(height: 24),
              _LevelCard(user: user),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      _Stat(
                        icon: Octicon(Octicons.flame, size: 18, color: c.accent),
                        value: '$streak',
                        label: 'Day streak',
                      ),
                      VerticalDivider(color: c.line, width: 1),
                      _Stat(
                        icon: Icon(Icons.emoji_events_rounded, size: 19, color: c.xp),
                        value: '$longest',
                        label: 'Longest',
                      ),
                      VerticalDivider(color: c.line, width: 1),
                      _Stat(
                        icon: Icon(Icons.bolt_rounded, size: 20, color: c.xp),
                        value: formatCount(user.weeklyXp),
                        label: 'XP this week',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const SectionHeader('Past year on GitHub'),
              AppCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        _GitHubCount(
                          glyph: Octicons.commit,
                          color: c.commit,
                          value: user.totalCommits,
                          label: 'Commits',
                        ),
                        _GitHubCount(
                          glyph: Octicons.pullRequest,
                          color: c.pullRequest,
                          value: user.totalPRs,
                          label: 'Pull requests',
                        ),
                        _GitHubCount(
                          glyph: Octicons.codeReview,
                          color: c.review,
                          value: user.totalReviews,
                          label: 'Reviews',
                        ),
                        _GitHubCount(
                          glyph: Octicons.issueOpened,
                          color: c.issue,
                          value: user.totalIssues,
                          label: 'Issues',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 18),
                    GitHubHeatmap(counts: user.contributionCounts),
                  ],
                ),
              ),
              if (user.githubUsername.isNotEmpty && !isDemo) ...[
                const SizedBox(height: 16),
                AppButton(
                  label: 'View on GitHub',
                  tone: ButtonTone.secondary,
                  leading: Octicon(Octicons.markGithub, size: 18, color: c.text),
                  onPressed: () => openExternal(Uri.https('github.com', '/${user.githubUsername}')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          UserAvatar(url: user.avatarUrl, name: user.name, size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: type.title.copyWith(fontSize: 22),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user.githubUsername.isNotEmpty && user.githubUsername != user.name)
                  Text(user.githubUsername, style: type.mono.copyWith(fontSize: 14)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Level ${user.level}', style: type.title.copyWith(fontSize: 22)),
              const Spacer(),
              Text('${formatCount(user.xp)} XP', style: type.caption.copyWith(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 14),
          ProgressTrack(value: user.levelProgress, height: 10),
          const SizedBox(height: 10),
          Text('${user.xpToNextLevel} XP to level ${user.level + 1}', style: type.caption),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final Widget icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Expanded(
      child: Column(
        children: [
          SizedBox(height: 22, child: Center(child: icon)),
          const SizedBox(height: 6),
          Text(value, style: type.number.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: type.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _GitHubCount extends StatelessWidget {
  const _GitHubCount({
    required this.glyph,
    required this.color,
    required this.value,
    required this.label,
  });

  final String glyph;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Expanded(
      child: Column(
        children: [
          Octicon(glyph, size: 17, color: color),
          const SizedBox(height: 6),
          Text(formatCompact(value), style: type.number.copyWith(fontSize: 18)),
          Text(label, style: type.label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
