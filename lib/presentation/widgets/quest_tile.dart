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
    case QuestType.mergedFix:
      return Octicons.gitMerge;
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
    case QuestType.mergedFix:
      // Your open pull requests, where the next merge will come from.
      return Uri.https('github.com', '/pulls');
  }
}

/// GitHub's colour for each kind of work.
Color questColor(AppPalette c, QuestType type) {
  switch (type) {
    case QuestType.commit:
      return c.commit;
    case QuestType.pullRequest:
      return c.pullRequest;
    case QuestType.codeReview:
      return c.review;
    case QuestType.issueFix:
      return c.issue;
    case QuestType.mergedFix:
      // The biggest reward on the board, so it gets the XP gold.
      return c.xp;
    case QuestType.activeDays:
      return c.accent;
  }
}

/// One quest, as a row inside a [CardList].
class QuestRow extends StatelessWidget {
  const QuestRow({super.key, required this.quest, this.onTap, this.showDescription = false});

  final QuestEntity quest;
  final VoidCallback? onTap;
  final bool showDescription;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final color = questColor(c, quest.type);
    final done = quest.isCompleted;
    final multi = quest.targetCount > 1;
    final count = quest.currentCount.clamp(0, quest.targetCount);
    final status =
        quest.isClaimed
            ? 'collected'
            : done
            ? 'done, ready to collect'
            : '$count of ${quest.targetCount}';

    return Semantics(
      button: onTap != null,
      label: '${quest.title}, ${quest.xpReward} XP, $status',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: done ? color : color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child:
                    done
                        ? Icon(Icons.check_rounded, size: 22, color: c.background)
                        : Octicon(questGlyph(quest.type), size: 17, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quest.title,
                      style: type.bodyStrong.copyWith(
                        color: quest.isClaimed ? c.textMuted : c.text,
                      ),
                    ),
                    if (multi && !done) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ProgressTrack(value: quest.progress, color: color, height: 6),
                          ),
                          const SizedBox(width: 10),
                          Text('$count/${quest.targetCount}', style: type.label),
                        ],
                      ),
                    ] else if (showDescription) ...[
                      const SizedBox(height: 2),
                      Text(
                        quest.description,
                        style: type.caption.copyWith(fontWeight: FontWeight.w500),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _Reward(quest: quest),
            ],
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
    final c = context.colors;
    final type = context.type;
    if (quest.isClaimable) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: c.accent.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '+${quest.xpReward} XP',
          style: type.label.copyWith(color: c.accent, fontSize: 13),
        ),
      );
    }
    return Text(
      quest.isClaimed ? 'Collected' : '${quest.xpReward} XP',
      style: type.label.copyWith(fontSize: 13),
    );
  }
}

/// A quest row that opens the GitHub page where you'd do the quest.
class QuestLink extends ConsumerWidget {
  const QuestLink({super.key, required this.quest, this.showDescription = false});

  final QuestEntity quest;
  final bool showDescription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QuestRow(
      quest: quest,
      showDescription: showDescription,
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

/// A group of quests in one card.
class QuestList extends StatelessWidget {
  const QuestList({super.key, required this.quests, this.showDescription = false});

  final List<QuestEntity> quests;
  final bool showDescription;

  @override
  Widget build(BuildContext context) {
    return CardList(
      dividerIndent: 68,
      children: [for (final q in quests) QuestLink(quest: q, showDescription: showDescription)],
    );
  }
}
