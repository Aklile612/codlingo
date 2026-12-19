import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    final type = context.type;
    final state = ref.watch(leaderboardProvider);
    final notifier = ref.read(leaderboardProvider.notifier);
    final isDemo = ref.watch(authProvider).isDemo;
    final me = state.me;
    final meShown = me != null && state.entries.any((e) => e.userId == me.userId);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              ScreenTitle(
                'League',
                subtitle:
                    state.periodEndsAt != null
                        ? Countdown(
                          target: state.periodEndsAt!,
                          builder:
                              (context, left) => Text(
                                'XP collected this week. Resets in ${formatTimeLeft(left)}.',
                                style: type.caption,
                              ),
                        )
                        : Text('XP collected this week. Resets every Monday.', style: type.caption),
              ),
              const SizedBox(height: 16),
              if (isDemo)
                const InfoBanner(
                  message: 'Sign in with GitHub to compete with everyone else on Codlingo.',
                )
              else
                _Standing(state: state),
              const SizedBox(height: 16),
              if (state.isLoading && state.entries.isEmpty)
                const LoadingCard(height: 200)
              else if (state.errorMessage != null)
                InfoBanner(
                  message: state.errorMessage!,
                  icon: Icons.cloud_off_rounded,
                  isError: true,
                  actionLabel: 'Retry',
                  onAction: notifier.refresh,
                )
              else if (state.entries.isEmpty)
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nobody is on the board yet', style: type.heading),
                      const SizedBox(height: 4),
                      Text(
                        'Finish a quest and collect the XP to take first place.',
                        style: type.caption,
                      ),
                      TextButton(
                        onPressed: () => context.go('/quests'),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: const Text('Go to quests'),
                      ),
                    ],
                  ),
                )
              else
                CardList(
                  dividerIndent: 68,
                  children: [
                    for (final entry in state.entries)
                      _EntryRow(entry: entry, isMe: entry.userId == me?.userId),
                    if (me != null && !meShown) _EntryRow(entry: me, isMe: true),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where the user stands and what it takes to climb.
class _Standing extends StatelessWidget {
  const _Standing({required this.state});

  final LeaderboardState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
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
      headline = "You're in first place";
      detail = 'Keep collecting to hold it.';
    } else if (rival != null) {
      headline = '${rival.weeklyXp - me.weeklyXp + 1} XP to pass ${rival.username}';
      detail = 'One finished quest could do it.';
    } else {
      headline = "You're number ${me.rank}";
      detail = 'Collect more XP to climb.';
    }

    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              me.weeklyXp == 0 ? '–' : '#${me.rank}',
              style: type.display.copyWith(
                fontSize: 36,
                fontWeight: FontWeight.w900,
                color: c.accent,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline, style: type.bodyStrong),
                const SizedBox(height: 2),
                Text(detail, style: type.caption),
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final podium = entry.rank >= 1 && entry.rank <= 3 && entry.weeklyXp > 0;

    return Semantics(
      label:
          'Rank ${entry.rank}, ${entry.username}${isMe ? ', you' : ''}, '
          '${entry.weeklyXp} XP',
      excludeSemantics: true,
      child: Container(
        color: isMe ? c.accent.withValues(alpha: 0.1) : null,
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text(
                '${entry.rank}',
                textAlign: TextAlign.center,
                style: type.number.copyWith(fontSize: 15, color: podium ? c.accent : c.textMuted),
              ),
            ),
            const SizedBox(width: 10),
            UserAvatar(url: entry.avatarUrl, name: entry.username, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMe ? '${entry.username} (you)' : entry.username,
                    style: type.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (entry.currentStreak > 0)
                    Row(
                      children: [
                        Octicon(Octicons.flame, size: 11, color: c.accent),
                        const SizedBox(width: 4),
                        Text('${entry.currentStreak}-day streak', style: type.label),
                      ],
                    ),
                ],
              ),
            ),
            Text('${formatCount(entry.weeklyXp)} XP', style: type.number.copyWith(fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
