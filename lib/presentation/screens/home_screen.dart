import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/quest_entity.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/services/gamification_service.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../widgets/celebration_sheet.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/github_heatmap.dart';
import '../widgets/issue_cards.dart';
import '../widgets/octicons.dart';
import '../widgets/quest_tile.dart';
import '../widgets/week_strip.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static Future<void> refreshAll(WidgetRef ref) async {
    await Future.wait([
      ref.read(authProvider.notifier).refreshProfile(),
      ref.read(questsProvider.notifier).refresh(),
      ref.read(issuePicksProvider.notifier).load(),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final quests = ref.watch(questsProvider);

    // The contribution calendar can lag behind the quest board by a few
    // minutes. If the board already saw work today, count today as lit.
    final now = DateTime.now();
    final todayKey = GamificationService.dateKey(now);
    final shippedToday = quests.daily.any(
      (q) => q.type != QuestType.activeDays && q.currentCount > 0,
    );
    final counts =
        shippedToday && (user.contributionCounts[todayKey] ?? 0) == 0
            ? {...user.contributionCounts, todayKey: 1}
            : user.contributionCounts;
    final activeToday = GamificationService.isActiveOn(counts, now);
    final streak = GamificationService.currentStreak(counts, now);
    final week = GamificationService.currentWeek(counts, now);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.xp,
          backgroundColor: AppColors.surface,
          onRefresh: () => refreshAll(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _TopBar(user: user, streak: streak, activeToday: activeToday),
              if (auth.isDemo) ...[
                const SizedBox(height: 14),
                NoticeBanner(
                  message: "You're looking at sample data.",
                  actionLabel: 'Sign in',
                  onAction: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                ),
              ] else if (auth.isOffline) ...[
                const SizedBox(height: 14),
                NoticeBanner(
                  message: 'Offline. Showing your last saved progress.',
                  icon: Icons.cloud_off_rounded,
                  color: AppColors.textSecondary,
                  actionLabel: 'Retry',
                  onAction: () => refreshAll(ref),
                ),
              ],
              const SizedBox(height: 28),
              _StreakHero(streak: streak, activeToday: activeToday, week: week),
              if (quests.canClaim) ...[
                const SizedBox(height: 20),
                ChunkyButton(
                  label: 'Collect ${quests.claimableXp} XP',
                  icon: Icons.bolt_rounded,
                  isLoading: quests.isClaiming,
                  onPressed: () => collectXp(context, ref),
                ),
              ],
              const SizedBox(height: 36),
              const _IssueSection(),
              const SizedBox(height: 36),
              SectionHeader(
                "Today's quests",
                subtitle: '${quests.dailyDone} of ${quests.daily.length} done',
                trailing: TextButton(
                  onPressed: () => context.go('/quests'),
                  child: const Text('All quests'),
                ),
              ),
              for (final quest in quests.daily) ...[
                QuestLink(quest: quest),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 26),
              const SectionHeader('Your year on GitHub'),
              Panel(child: GitHubHeatmap(counts: counts)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.user, required this.streak, required this.activeToday});

  final UserEntity user;
  final int streak;
  final bool activeToday;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Profile',
          child: GestureDetector(
            onTap: () => context.go('/profile'),
            child: UserAvatar(url: user.avatarUrl, name: user.name, size: 40),
          ),
        ),
        const Spacer(),
        StatChip(
          icon: Octicon(
            Octicons.flame,
            size: 20,
            color: activeToday ? AppColors.flame : AppColors.textMuted,
          ),
          value: '$streak',
          color: activeToday ? AppColors.flame : AppColors.textSecondary,
          semanticLabel: '$streak day streak',
        ),
        const SizedBox(width: 18),
        StatChip(
          icon: const Icon(Icons.favorite_rounded, size: 20, color: AppColors.heart),
          value: '${user.hearts}',
          color: AppColors.heart,
          semanticLabel: '${user.hearts} of ${user.maxHearts} hearts',
        ),
        const SizedBox(width: 18),
        StatChip(
          icon: const Icon(Icons.bolt_rounded, size: 22, color: AppColors.xp),
          value: formatCount(user.xp),
          color: AppColors.xp,
          semanticLabel: '${user.xp} XP',
        ),
      ],
    );
  }
}

class _StreakHero extends StatelessWidget {
  const _StreakHero({required this.streak, required this.activeToday, required this.week});

  final int streak;
  final bool activeToday;
  final List<DayActivity> week;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          GamificationService.streakHeadline(streak: streak, activeToday: activeToday),
          style: AppText.display,
        ),
        const SizedBox(height: 8),
        if (activeToday)
          Text('Anything else you ship today is extra XP.', style: AppText.body)
        else
          Countdown(
            target: nextLocalMidnight(),
            builder:
                (context, left) => Text(
                  streak > 0
                      ? '${formatTimeLeft(left)} left to keep your streak.'
                      : '${formatTimeLeft(left)} left in the day. A typo fix counts.',
                  style: AppText.body.copyWith(color: AppColors.flame, fontWeight: FontWeight.w600),
                ),
          ),
        const SizedBox(height: 18),
        Panel(padding: const EdgeInsets.fromLTRB(14, 14, 14, 12), child: WeekStrip(days: week)),
      ],
    );
  }
}

class _IssueSection extends ConsumerWidget {
  const _IssueSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picks = ref.watch(issuePicksProvider);
    final fixXp = ref.watch(
      questsProvider.select(
        (s) => s.daily
            .where((q) => q.type == QuestType.issueFix)
            .fold(0, (sum, q) => sum + q.xpReward),
      ),
    );
    final started = picks.started;
    final next = picks.next;

    final Widget body;
    if (started != null) {
      body = StartedIssueCard(
        pick: started,
        startedAt: picks.startedAt,
        onOpenedPr: () => finishIssue(ref),
        onDrop: () => confirmDropIssue(context, ref),
      );
    } else if (next != null) {
      body = IssuePickCard(
        pick: next,
        onStart: () => startIssue(ref, next),
        onSkip: () => skipIssue(ref, next),
      );
    } else if (!picks.loaded || picks.isLoading) {
      body = const LoadingBlock(height: 240);
    } else {
      body = const IssueEmptyCard();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          started != null ? 'Your issue' : 'Your next issue',
          subtitle:
              started != null
                  ? 'Get the PR in and Fix an issue pays $fixXp XP.'
                  : 'Open, unassigned, and picked for the code you write.',
        ),
        body,
      ],
    );
  }
}
