import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../widgets/buttons.dart';
import '../widgets/celebration_sheet.dart';
import '../widgets/common.dart';
import '../widgets/issue_cards.dart';
import '../widgets/quest_tile.dart';

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.type;
    final quests = ref.watch(questsProvider);
    final picks = ref.watch(issuePicksProvider);
    final queue = picks.queue;
    final isDemo = ref.watch(authProvider.select((s) => s.isDemo));

    final String syncLine;
    if (quests.isLoading) {
      syncLine = 'Checking GitHub…';
    } else if (quests.lastSynced != null) {
      syncLine = 'Checked GitHub ${formatAgo(quests.lastSynced!)}';
    } else {
      syncLine = 'Progress comes from your GitHub activity.';
    }

    Widget resetsIn(DateTime target) => Countdown(
      target: target,
      builder: (context, left) => Text('Resets in ${formatTimeLeft(left)}', style: type.caption),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh:
              () => Future.wait([
                ref.read(questsProvider.notifier).refresh(),
                ref.read(issuePicksProvider.notifier).load(),
              ]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              ScreenTitle('Quests', subtitle: Text(syncLine, style: type.caption)),
              if (quests.notice != null) ...[
                const SizedBox(height: 16),
                InfoBanner(
                  message: quests.notice!,
                  actionLabel: isDemo ? null : 'Retry',
                  onAction: isDemo ? null : () => ref.read(questsProvider.notifier).refresh(),
                ),
              ],
              if (quests.canClaim) ...[const SizedBox(height: 16), _CollectCard(quests: quests)],
              const SizedBox(height: 28),
              SectionHeader('Today', trailing: resetsIn(nextLocalMidnight())),
              QuestList(quests: quests.daily, showDescription: true),
              const SizedBox(height: 28),
              SectionHeader(
                'This week',
                trailing: resetsIn(quests.weekEndsAt ?? nextLocalMonday()),
              ),
              QuestList(quests: quests.weekly, showDescription: true),
              const SizedBox(height: 28),
              SectionHeader(
                'Issues for you',
                trailing:
                    picks.isLoading
                        ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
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
                CardList(
                  dividerIndent: 64,
                  children: [for (final pick in queue.take(10)) IssueRow(pick: pick)],
                )
              else if (!picks.loaded || picks.isLoading)
                const LoadingCard()
              else
                const IssueEmptyCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectCard extends ConsumerWidget {
  const _CollectCard({required this.quests});

  final QuestsState quests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.type;
    final count = quests.claimable.length;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${quests.claimableXp} XP ready', style: type.heading),
                const SizedBox(height: 2),
                Text(
                  count == 1 ? 'You finished a quest.' : 'You finished $count quests.',
                  style: type.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppButton(
            label: 'Collect',
            expand: false,
            compact: true,
            isLoading: quests.isClaiming,
            onPressed: () => collectXp(context, ref),
          ),
        ],
      ),
    );
  }
}
