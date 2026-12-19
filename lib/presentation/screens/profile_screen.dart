import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/services/gamification_service.dart';
import '../../providers/auth_providers.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/github_heatmap.dart';
import '../widgets/hearts_indicator.dart';
import '../widgets/league_badge.dart';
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

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.xp,
          backgroundColor: AppColors.surface,
          onRefresh: () => ref.read(authProvider.notifier).refreshProfile(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(Icons.settings_rounded),
                ),
              ),
              _Header(user: user),
              const SizedBox(height: 24),
              _LevelCard(user: user),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: const Octicon(Octicons.flame, size: 20, color: AppColors.flame),
                      value: '${user.currentStreak}',
                      label: 'Day streak',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      icon: const Icon(Icons.emoji_events_rounded, size: 20, color: AppColors.gold),
                      value: '${user.longestStreak}',
                      label: 'Longest streak',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: const Icon(Icons.bolt_rounded, size: 22, color: AppColors.xp),
                      value: formatCount(user.xp),
                      label: 'Total XP',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      icon: const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: AppColors.review,
                      ),
                      value: formatCount(user.weeklyXp),
                      label: 'XP this week',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const SectionHeader('Hearts'),
              _HeartsCard(user: user),
              const SizedBox(height: 32),
              const SectionHeader('Leagues'),
              _LeagueCard(xp: user.xp),
              const SizedBox(height: 32),
              const SectionHeader('Past year on GitHub'),
              Panel(
                child: Column(
                  children: [
                    Row(
                      children: [
                        _GitHubCount(
                          glyph: Octicons.commit,
                          color: AppColors.commit,
                          value: user.totalCommits,
                          label: 'Commits',
                        ),
                        _GitHubCount(
                          glyph: Octicons.pullRequest,
                          color: AppColors.pullRequest,
                          value: user.totalPRs,
                          label: 'PRs',
                        ),
                        _GitHubCount(
                          glyph: Octicons.codeReview,
                          color: AppColors.review,
                          value: user.totalReviews,
                          label: 'Reviews',
                        ),
                        _GitHubCount(
                          glyph: Octicons.issueOpened,
                          color: AppColors.issue,
                          value: user.totalIssues,
                          label: 'Issues',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 16),
                    GitHubHeatmap(counts: user.contributionCounts),
                  ],
                ),
              ),
              if (user.githubUsername.isNotEmpty && !ref.watch(authProvider).isDemo) ...[
                const SizedBox(height: 20),
                ChunkyButton.secondary(
                  label: 'Open your GitHub profile',
                  leading: const Octicon(
                    Octicons.markGithub,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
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
    return Column(
      children: [
        UserAvatar(
          url: user.avatarUrl,
          name: user.name,
          size: 92,
          ringColor: AppColors.forLeague(user.leagueTier),
        ),
        const SizedBox(height: 14),
        Text(user.name, style: AppText.title, textAlign: TextAlign.center),
        if (user.displayName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(user.githubUsername, style: AppText.caption),
        ],
        const SizedBox(height: 10),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LeagueBadge(tier: user.leagueTier, size: 24),
            const SizedBox(width: 6),
            Text(
              '${user.leagueTier} league',
              style: AppText.bodyStrong.copyWith(color: AppColors.forLeague(user.leagueTier)),
            ),
          ],
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Level ${user.level}', style: AppText.heading),
              const Spacer(),
              Text(
                '${user.xpIntoLevel} / ${AppConstants.xpPerLevel} XP',
                style: AppText.small.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProgressTrack(value: user.levelProgress, height: 14),
          const SizedBox(height: 10),
          Text('${user.xpToNextLevel} XP to level ${user.level + 1}', style: AppText.caption),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.value, required this.label});

  final Widget icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      radius: 16,
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: AppText.title.copyWith(fontSize: 20)),
                Text(label, style: AppText.small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeartsCard extends StatelessWidget {
  const _HeartsCard({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final String status;
    if (user.hearts == 0) {
      status = 'Out of hearts. Ship something today to start winning them back.';
    } else if (user.hasFullHearts) {
      status = 'Full hearts. Nice.';
    } else {
      final missing = user.maxHearts - user.hearts;
      status =
          missing == 1
              ? 'One heart down. Ship today to win it back.'
              : '$missing hearts down. Each day you ship wins one back.';
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeartsRow(hearts: user.hearts, maxHearts: user.maxHearts, size: 28),
          const SizedBox(height: 12),
          Text(status, style: AppText.bodyStrong),
          const SizedBox(height: 4),
          Text(
            'Every full day without a contribution costs a heart. Every day you ship wins one back.',
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}

class _LeagueCard extends StatelessWidget {
  const _LeagueCard({required this.xp});

  final int xp;

  @override
  Widget build(BuildContext context) {
    final tier = GamificationService.leagueTier(xp);
    final next = GamificationService.nextLeague(xp);

    if (next == null) {
      return Panel(
        child: Row(
          children: [
            LeagueBadge(tier: tier, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Text('Diamond is the top league. You made it.', style: AppText.bodyStrong),
            ),
          ],
        ),
      );
    }

    final floor = switch (tier) {
      AppConstants.leagueSilver => AppConstants.silverXp,
      AppConstants.leagueGold => AppConstants.goldXp,
      _ => 0,
    };
    final ceiling = xp + next.xpNeeded;
    final progress = (xp - floor) / (ceiling - floor);

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LeagueBadge(tier: tier, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: ProgressTrack(
                  value: progress,
                  color: AppColors.forLeague(next.tier),
                  height: 12,
                ),
              ),
              const SizedBox(width: 10),
              LeagueBadge(tier: next.tier, size: 36),
            ],
          ),
          const SizedBox(height: 12),
          Text('${formatCount(next.xpNeeded)} XP to ${next.tier}', style: AppText.bodyStrong),
          const SizedBox(height: 2),
          Text(
            'Leagues go by total XP: Silver at ${formatCount(AppConstants.silverXp)}, '
            'Gold at ${formatCount(AppConstants.goldXp)}, '
            'Diamond at ${formatCount(AppConstants.diamondXp)}.',
            style: AppText.caption,
          ),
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
    return Expanded(
      child: Column(
        children: [
          Octicon(glyph, size: 18, color: color),
          const SizedBox(height: 6),
          Text(formatCompact(value), style: AppText.number.copyWith(fontSize: 17)),
          Text(label, style: AppText.small),
        ],
      ),
    );
  }
}
