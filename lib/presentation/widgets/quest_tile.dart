import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/issue_pick.dart';
import '../../domain/entities/quest_entity.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import 'common.dart';
import 'octicons.dart';
import 'xp_progress_bar.dart';

Color questColor(QuestType type) {
  switch (type) {
    case QuestType.commit:
      return AppColors.commit;
    case QuestType.pullRequest:
      return AppColors.pullRequest;
    case QuestType.codeReview:
      return AppColors.review;
    case QuestType.issueFix:
      return AppColors.issue;
    case QuestType.activeDays:
      return AppColors.flame;
  }
}

String questGlyph(QuestType type) {
  switch (type) {
    case QuestType.commit:
      return Octicons.commit;
    case QuestType.pullRequest:
      return Octicons.pullRequest;
    case QuestType.codeReview:
      return Octicons.codeReview;
    case QuestType.issueFix:
      return Octicons.issueClosed;
    case QuestType.activeDays:
      return Octicons.flame;
  }
}

/// Where on GitHub you'd go to do this quest.
Uri questActionUrl(
  QuestEntity quest, {
  required String username,
  IssuePick? startedIssue,
  IssuePick? nextIssue,
}) {
  switch (quest.type) {
    case QuestType.commit:
    case QuestType.activeDays:
      return username.isEmpty
          ? Uri.https('github.com', '/')
          : Uri.https('github.com', '/$username', {'tab': 'repositories'});
    case QuestType.pullRequest:
      final issue = startedIssue;
      if (issue != null && issue.repoUrl.isNotEmpty) return Uri.parse(issue.repoUrl);
      return Uri.https('github.com', '/pulls');
    case QuestType.codeReview:
      return Uri.https('github.com', '/pulls/review-requested');
    case QuestType.issueFix:
      final issue = startedIssue ?? nextIssue;
      if (issue != null) return Uri.parse(issue.url);
      return Uri.https('github.com', '/issues', {
        'q': 'is:open is:issue label:"good first issue" no:assignee',
      });
  }
}

class QuestTile extends StatelessWidget {
  const QuestTile({super.key, required this.quest, this.onTap});

  final QuestEntity quest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = questColor(quest.type);
    final done = quest.isCompleted;
    final status =
        quest.isClaimed
            ? 'collected'
            : done
            ? 'done, ready to collect'
            : '${quest.currentCount} of ${quest.targetCount}';

    return Semantics(
      button: onTap != null,
      label: '${quest.title}, ${quest.xpReward} XP, $status',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: quest.isClaimable ? AppColors.xp : AppColors.line,
            width: quest.isClaimable ? 2 : 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: done ? color : color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child:
                      done
                          ? const Icon(Icons.check_rounded, color: AppColors.ink, size: 26)
                          : Octicon(questGlyph(quest.type), size: 22, color: color),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(quest.title, style: AppText.bodyStrong),
                      const SizedBox(height: 2),
                      Text(
                        quest.description,
                        style: AppText.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ProgressTrack(value: quest.progress, color: color, height: 8),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${quest.currentCount.clamp(0, quest.targetCount)}/${quest.targetCount}',
                            style: AppText.small.copyWith(
                              color: done ? color : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _Reward(quest: quest),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({required this.quest});

  final QuestEntity quest;

  @override
  Widget build(BuildContext context) {
    if (quest.isClaimed) {
      return Column(
        children: [
          const Icon(Icons.bolt_rounded, color: AppColors.textMuted, size: 20),
          Text('+${quest.xpReward}', style: AppText.small),
        ],
      );
    }
    final ready = quest.isClaimable;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: ready ? AppColors.xp : AppColors.xp.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, size: 16, color: ready ? AppColors.ink : AppColors.xp),
          Text(
            '${quest.xpReward}',
            style: AppText.number.copyWith(
              fontSize: 14,
              color: ready ? AppColors.ink : AppColors.xp,
            ),
          ),
        ],
      ),
    );
  }
}

/// A quest tile that opens the GitHub page where you'd do the quest.
class QuestLink extends ConsumerWidget {
  const QuestLink({super.key, required this.quest});

  final QuestEntity quest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QuestTile(
      quest: quest,
      onTap: () {
        final user = ref.read(currentUserProvider);
        final picks = ref.read(issuePicksProvider);
        openExternal(
          questActionUrl(
            quest,
            username: user?.githubUsername ?? '',
            startedIssue: picks.started,
            nextIssue: picks.next,
          ),
        );
      },
    );
  }
}
