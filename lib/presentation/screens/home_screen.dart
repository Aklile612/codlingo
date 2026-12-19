import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/theme/app_theme.dart';
import '../../domain/entities/user_entity.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../../providers/streak_providers.dart';
import '../widgets/buttons.dart';
import '../widgets/celebration_sheet.dart';
import '../widgets/common.dart';
import '../widgets/issue_cards.dart';
import '../widgets/quest_tile.dart';
import '../widgets/recent_heatmap.dart';
import '../widgets/streak_ring.dart';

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
    final status = ref.watch(streakStatusProvider);
    if (user == null || status == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final quests = ref.watch(questsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => refreshAll(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _TopBar(user: user),
              if (auth.isDemo) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  message: "You're looking at sample data.",
                  actionLabel: 'Sign in',
                  onAction: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                ),
              ] else if (auth.isOffline) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  message: "You're offline. This is your last saved progress.",
                  icon: Icons.cloud_off_rounded,
                  actionLabel: 'Retry',
                  onAction: () => refreshAll(ref),
                ),
              ],
              const SizedBox(height: 28),
              Center(child: StreakRing(streak: status.streak, activeToday: status.activeToday)),
              const SizedBox(height: 18),
              _StatusLine(status: status),
              if (quests.canClaim) ...[
                const SizedBox(height: 20),
                AppButton(
                  label: 'Collect ${quests.claimableXp} XP',
                  isLoading: quests.isClaiming,
                  onPressed: () => collectXp(context, ref),
                ),
              ],
              const SizedBox(height: 28),
              _RecentWeeks(counts: status.counts),
              const SizedBox(height: 32),
              SectionHeader(
                'Today',
                trailing: Text(
                  '${quests.dailyDone} of ${quests.daily.length}',
                  style: context.type.caption.copyWith(fontSize: 14),
                ),
              ),
              QuestList(quests: quests.daily),
              const SizedBox(height: 32),
              const _IssueSection(),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Profile',
            child: GestureDetector(
              onTap: () => context.go('/profile'),
              child: UserAvatar(url: user.avatarUrl, name: user.name, size: 38),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(DateFormat.EEEE().format(DateTime.now()), style: type.title)),
          Semantics(
            label: '${user.xp} XP',
            excludeSemantics: true,
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, size: 20, color: c.xp),
                const SizedBox(width: 2),
                Text(formatCount(user.xp), style: type.number.copyWith(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the ring means right now, in one line.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status});

  final StreakStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.type.heading.copyWith(fontSize: 17);

    if (status.activeToday) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_rounded, size: 20, color: c.success),
          const SizedBox(width: 8),
          Text('Shipped today. Your streak is safe.', style: style.copyWith(color: c.success)),
        ],
      );
    }
    return Countdown(
      target: nextLocalMidnight(),
      builder:
          (context, left) => Text(
            status.streak > 0
                ? '${formatTimeLeft(left)} left to make it ${status.streak + 1}'
                : '${formatTimeLeft(left)} left to start a streak',
            textAlign: TextAlign.center,
            style: style.copyWith(color: c.accent),
          ),
    );
  }
}

class _RecentWeeks extends StatelessWidget {
  const _RecentWeeks({required this.counts});

  final Map<String, int> counts;

  static const _weeks = 18;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final total = RecentHeatmap.total(counts, _weeks);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Last $_weeks weeks', style: type.heading.copyWith(fontSize: 15)),
              ),
              Text(
                total == 1 ? '1 contribution' : '${formatCount(total)} contributions',
                style: type.caption,
              ),
            ],
          ),
          const SizedBox(height: 14),
          RecentHeatmap(counts: counts, weeks: _weeks),
        ],
      ),
    );
  }
}

class _IssueSection extends ConsumerWidget {
  const _IssueSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picks = ref.watch(issuePicksProvider);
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
      body = const LoadingCard(height: 240);
    } else {
      body = const IssueEmptyCard();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionHeader(started != null ? 'Your issue' : 'Your next issue'), body],
    );
  }
}
