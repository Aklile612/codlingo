import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/league_entry_entity.dart';
import '../../providers/auth_providers.dart';
import '../../providers/leaderboard_providers.dart';
import '../widgets/common.dart';
import '../widgets/octicons.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leaderboardProvider);
    final notifier = ref.read(leaderboardProvider.notifier);
    final isDemo = ref.watch(authProvider).isDemo;
    final weekly = state.selectedPeriod == 'weekly';
    final me = state.me;
    final meShown = me != null && state.entries.any((e) => e.userId == me.userId);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.xp,
          backgroundColor: AppColors.surface,
          onRefresh: notifier.refreshLeaderboard,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Semantics(
                header: true,
                child: Text('League', style: AppText.display.copyWith(fontSize: 30)),
              ),
              const SizedBox(height: 4),
              Text(
                weekly
                    ? 'Ranked by XP collected this week. A fresh board every Monday.'
                    : 'Ranked by XP collected this month.',
                style: AppText.caption,
              ),
              const SizedBox(height: 18),
              _PeriodToggle(
                weekly: weekly,
                onChanged: (w) => notifier.switchPeriod(w ? 'weekly' : 'monthly'),
              ),
              if (state.periodEndsAt != null) ...[
                const SizedBox(height: 14),
                Countdown(
                  target: state.periodEndsAt!,
                  builder:
                      (context, left) => Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 16, color: AppColors.textMuted),
                          const SizedBox(width: 6),
                          Text('Ends in ${formatTimeLeft(left)}', style: AppText.caption),
                        ],
                      ),
                ),
              ],
              const SizedBox(height: 16),
              if (isDemo)
                const NoticeBanner(
                  message: 'Sign in with GitHub to compete with everyone else using Codlingo.',
                )
              else
                _Standing(state: state),
              const SizedBox(height: 18),
              if (state.isLoading && state.entries.isEmpty)
                const LoadingBlock(height: 200)
              else if (state.errorMessage != null)
                NoticeBanner(
                  message: state.errorMessage!,
                  icon: Icons.cloud_off_rounded,
                  color: AppColors.heart,
                  actionLabel: 'Retry',
                  onAction: notifier.refreshLeaderboard,
                )
              else if (state.entries.isEmpty)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nobody is on the board yet', style: AppText.heading),
                      const SizedBox(height: 4),
                      Text(
                        'Finish a quest and collect the XP. You go straight to first.',
                        style: AppText.caption,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => context.go('/quests'),
                        child: const Text('Go to quests'),
                      ),
                    ],
                  ),
                )
              else ...[
                for (final entry in state.entries) ...[
                  _EntryRow(entry: entry, isMe: entry.userId == me?.userId),
                  const SizedBox(height: 8),
                ],
                if (me != null && !meShown) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Center(child: Icon(Icons.more_vert_rounded, color: AppColors.textMuted)),
                  ),
                  _EntryRow(entry: me, isMe: true),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.weekly, required this.onChanged});

  final bool weekly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, bool value) {
      final selected = weekly == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.surfaceRaised : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: AppText.bodyStrong.copyWith(
                  fontSize: 14,
                  color: selected ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [option('This week', true), option('This month', false)]),
    );
  }
}

/// Where the user stands and what it takes to climb.
class _Standing extends StatelessWidget {
  const _Standing({required this.state});

  final LeaderboardState state;

  @override
  Widget build(BuildContext context) {
    final me = state.me;
    if (me == null || state.isLoading || state.errorMessage != null) {
      return const SizedBox.shrink();
    }

    final String headline;
    final String detail;
    final rival = state.rival;
    if (me.weeklyXp == 0) {
      headline = "You're not on the board yet";
      detail = 'Collect XP from any quest to join.';
    } else if (me.rank == 1) {
      headline = "You're in first";
      detail = 'Keep collecting to hold it.';
    } else if (rival != null) {
      final gap = rival.weeklyXp - me.weeklyXp + 1;
      headline = '$gap XP to pass ${rival.username}';
      detail = "You're number ${me.rank}. One finished quest could do it.";
    } else {
      headline = "You're number ${me.rank}";
      detail = 'Collect more XP to climb.';
    }

    return Panel(
      borderColor: AppColors.pullRequest.withValues(alpha: 0.6),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.pullRequest.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              me.weeklyXp == 0 ? '–' : '${me.rank}',
              style: AppText.title.copyWith(color: AppColors.pullRequest),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline, style: AppText.bodyStrong),
                const SizedBox(height: 2),
                Text(detail, style: AppText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.isMe});

  final LeagueEntryEntity entry;
  final bool isMe;

  static const _medals = [AppColors.gold, AppColors.silver, AppColors.bronze];

  @override
  Widget build(BuildContext context) {
    final medal =
        entry.rank >= 1 && entry.rank <= 3 && entry.weeklyXp > 0 ? _medals[entry.rank - 1] : null;

    return Semantics(
      label:
          'Rank ${entry.rank}, ${entry.username}${isMe ? ', you' : ''}, '
          '${entry.weeklyXp} XP',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isMe ? AppColors.surfaceRaised : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isMe ? AppColors.xp : Colors.transparent, width: 1.5),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child:
                  medal != null
                      ? Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
                        child: Text(
                          '${entry.rank}',
                          style: AppText.small.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                      : Text(
                        '${entry.rank}',
                        textAlign: TextAlign.center,
                        style: AppText.bodyStrong.copyWith(color: AppColors.textMuted),
                      ),
            ),
            const SizedBox(width: 10),
            UserAvatar(url: entry.avatarUrl, name: entry.username, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMe ? '${entry.username} (you)' : entry.username,
                    style: AppText.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (entry.currentStreak > 0)
                    Row(
                      children: [
                        const Octicon(Octicons.flame, size: 12, color: AppColors.flame),
                        const SizedBox(width: 4),
                        Text(
                          '${entry.currentStreak} day streak',
                          style: AppText.small.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Text(
              '${formatCount(entry.weeklyXp)} XP',
              style: AppText.number.copyWith(color: isMe ? AppColors.xp : AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
