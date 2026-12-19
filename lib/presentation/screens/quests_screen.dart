import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../widgets/celebration_sheet.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/issue_cards.dart';
import '../widgets/quest_tile.dart';

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quests = ref.watch(questsProvider);
    final picks = ref.watch(issuePicksProvider);

    final String syncLine;
    if (quests.isLoading) {
      syncLine = 'Checking GitHub…';
    } else if (quests.lastSynced != null) {
      syncLine = 'Checked GitHub ${formatAgo(quests.lastSynced!)}. Pull down to check again.';
    } else {
      syncLine = 'Progress comes straight from your GitHub activity.';
    }

    final queue = picks.queue;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.xp,
          backgroundColor: AppColors.surface,
          onRefresh:
              () => Future.wait([
                ref.read(questsProvider.notifier).refresh(),
                ref.read(issuePicksProvider.notifier).load(),
              ]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Semantics(
                header: true,
                child: Text('Quests', style: AppText.display.copyWith(fontSize: 30)),
              ),
              const SizedBox(height: 4),
              Text(syncLine, style: AppText.caption),
              if (quests.notice != null) ...[
                const SizedBox(height: 14),
                NoticeBanner(
                  message: quests.notice!,
                  actionLabel: 'Retry',
                  onAction: () => ref.read(questsProvider.notifier).refresh(),
                ),
              ],
              if (quests.canClaim) ...[const SizedBox(height: 18), _ClaimBanner(quests: quests)],
              const SizedBox(height: 28),
              SectionHeader(
                'Today',
                trailing: Countdown(
                  target: nextLocalMidnight(),
                  builder:
                      (context, left) =>
                          Text('Resets in ${formatTimeLeft(left)}', style: AppText.small),
                ),
              ),
              for (final quest in quests.daily) ...[
                QuestLink(quest: quest),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 22),
              SectionHeader(
                'This week',
                trailing: Countdown(
                  target: quests.weekEndsAt ?? nextLocalMonday(),
                  builder:
                      (context, left) =>
                          Text('Resets in ${formatTimeLeft(left)}', style: AppText.small),
                ),
              ),
              for (final quest in quests.weekly) ...[
                QuestLink(quest: quest),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 22),
              SectionHeader(
                'Issues picked for you',
                subtitle: 'Open and unassigned. Tap one to read it.',
                trailing:
                    picks.isLoading
                        ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        )
                        : TextButton(
                          onPressed:
                              () => ref.read(issuePicksProvider.notifier).load(forceRefresh: true),
                          child: const Text('Refresh'),
                        ),
              ),
              if (picks.started != null) ...[
                StartedIssueCard(
                  pick: picks.started!,
                  startedAt: picks.startedAt,
                  onOpenedPr: () => finishIssue(ref),
                  onDrop: () => confirmDropIssue(context, ref),
                ),
                const SizedBox(height: 12),
              ],
              if (queue.isNotEmpty)
                for (final pick in queue.take(10)) ...[
                  IssueRow(pick: pick),
                  const SizedBox(height: 10),
                ]
              else if (!picks.loaded || picks.isLoading)
                const LoadingBlock()
              else
                const IssueEmptyCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClaimBanner extends ConsumerWidget {
  const _ClaimBanner({required this.quests});

  final QuestsState quests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = quests.claimable.length;
    return Panel(
      borderColor: AppColors.xp,
      color: AppColors.xp.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: AppColors.xp, size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${quests.claimableXp} XP waiting',
                      style: AppText.title.copyWith(color: AppColors.xp),
                    ),
                    Text(
                      count == 1 ? 'You finished a quest.' : 'You finished $count quests.',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ChunkyButton(
            label: 'Collect',
            isLoading: quests.isClaiming,
            onPressed: () => collectXp(context, ref),
          ),
        ],
      ),
    );
  }
}
