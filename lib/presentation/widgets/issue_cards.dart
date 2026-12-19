import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/issue_pick.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import 'chunky_button.dart';
import 'common.dart';
import 'octicons.dart';

final Uri goodFirstIssueSearch = Uri.https('github.com', '/issues', {
  'q': 'is:open is:issue label:"good first issue" no:assignee',
});

// ── Actions shared by Home and Quests ──────────────────────

Future<void> startIssue(WidgetRef ref, IssuePick pick) async {
  await ref.read(issuePicksProvider.notifier).start(pick);
  await openExternal(Uri.parse(pick.url));
}

Future<void> skipIssue(WidgetRef ref, IssuePick pick) async {
  await ref.read(issuePicksProvider.notifier).skip(pick);
  AppGlobals.showMessage("Skipped. You won't see that one again.");
}

Future<void> finishIssue(WidgetRef ref) async {
  await ref.read(issuePicksProvider.notifier).finish();
  await ref.read(questsProvider.notifier).refresh();
  final fixReady = ref.read(questsProvider).all.any((q) => q.id == 'daily_issue' && q.isClaimable);
  AppGlobals.showMessage(
    fixReady
        ? 'GitHub linked your PR. Fix an issue is ready to collect.'
        : 'Nice work. GitHub can take a few minutes to link the PR; '
            'Fix an issue fills in when it does.',
  );
}

Future<void> confirmDropIssue(BuildContext context, WidgetRef ref) async {
  final drop = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Drop this issue?', style: AppText.heading),
          content: Text(
            "It won't be suggested again. You'll get the next pick instead.",
            style: AppText.body,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep it'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.heart),
              child: const Text('Drop it'),
            ),
          ],
        ),
  );
  if (drop == true) await ref.read(issuePicksProvider.notifier).drop();
}

Future<void> showIssueSheet(BuildContext context, WidgetRef ref, IssuePick pick) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder:
        (sheetContext) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: IssuePickCard(
              pick: pick,
              onStart: () {
                Navigator.of(sheetContext).pop();
                startIssue(ref, pick);
              },
              onSkip: () {
                Navigator.of(sheetContext).pop();
                skipIssue(ref, pick);
              },
            ),
          ),
        ),
  );
}

// ── Cards ──────────────────────────────────────────────────

class _RepoLine extends StatelessWidget {
  const _RepoLine({required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        UserAvatar(url: pick.ownerAvatarUrl, name: pick.owner, size: 26, square: true),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            pick.repoFullName,
            style: AppText.mono.copyWith(color: AppColors.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (pick.stars > 0) ...[
          const SizedBox(width: 8),
          const Octicon(Octicons.starFill, size: 14, color: AppColors.xp),
          const SizedBox(width: 4),
          Text(
            formatCompact(pick.stars),
            style: AppText.small.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _IssueMeta extends StatelessWidget {
  const _IssueMeta({required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context) {
    final labels = pick.labels.take(3).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Pill('#${pick.number}', color: AppColors.issue, mono: true),
        for (final label in labels) Pill(label, color: _labelColor(label)),
        if (pick.language != null && pick.language!.isNotEmpty)
          Pill(pick.language!, color: AppColors.review),
        if (pick.comments > 0) Pill(pick.comments == 1 ? '1 comment' : '${pick.comments} comments'),
      ],
    );
  }

  static Color _labelColor(String label) {
    final l = label.toLowerCase();
    if (l.contains('good first') || l.contains('beginner') || l.contains('easy')) {
      return AppColors.commit;
    }
    if (l.contains('help')) return AppColors.review;
    if (l.contains('doc')) return AppColors.pullRequest;
    if (l.contains('bug')) return AppColors.heart;
    return AppColors.textSecondary;
  }
}

/// One recommended issue, with the choice to take it on or pass.
class IssuePickCard extends StatelessWidget {
  const IssuePickCard({super.key, required this.pick, required this.onStart, required this.onSkip});

  final IssuePick pick;
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RepoLine(pick: pick),
          const SizedBox(height: 14),
          Text(
            pick.title,
            style: AppText.heading.copyWith(fontSize: 19, height: 1.25),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          if (pick.bodyPreview.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              pick.bodyPreview.trim(),
              style: AppText.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          _IssueMeta(pick: pick),
          if (pick.matchReason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.xp),
                const SizedBox(width: 6),
                Expanded(child: Text(pick.matchReason, style: AppText.caption)),
              ],
            ),
          ],
          const SizedBox(height: 16),
          ChunkyButton(label: 'Start this issue', onPressed: onStart),
          Row(
            children: [
              TextButton(onPressed: onSkip, child: const Text('Skip')),
              const Spacer(),
              TextButton.icon(
                onPressed: () => openExternal(Uri.parse(pick.url)),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Read on GitHub'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The issue the user said they'd fix, and what's left to do.
class StartedIssueCard extends StatelessWidget {
  const StartedIssueCard({
    super.key,
    required this.pick,
    required this.startedAt,
    required this.onOpenedPr,
    required this.onDrop,
  });

  final IssuePick pick;
  final DateTime? startedAt;
  final VoidCallback onOpenedPr;
  final VoidCallback onDrop;

  @override
  Widget build(BuildContext context) {
    return Panel(
      borderColor: AppColors.issue.withValues(alpha: 0.6),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Octicon(Octicons.issueOpened, size: 16, color: AppColors.issue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "You're fixing",
                  style: AppText.caption.copyWith(
                    color: AppColors.issue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (startedAt != null) Text('Started ${formatAgo(startedAt!)}', style: AppText.small),
            ],
          ),
          const SizedBox(height: 12),
          _RepoLine(pick: pick),
          const SizedBox(height: 10),
          Text(
            pick.title,
            style: AppText.heading.copyWith(fontSize: 19, height: 1.25),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          const _Step(number: 1, text: "Read the issue and leave a comment saying you're on it."),
          const _Step(number: 2, text: 'Fork the repo and make the fix on a new branch.'),
          _Step(
            number: 3,
            text: 'Open a pull request with this line in its description:',
            child: _CopyLine(text: pick.closingLine),
          ),
          const _Step(
            number: 4,
            text: 'Come back here. Once GitHub links the PR, Fix an issue is ready to collect.',
            last: true,
          ),
          const SizedBox(height: 6),
          ChunkyButton(
            label: 'Open the issue',
            leading: const Octicon(Octicons.markGithub, size: 20, color: AppColors.ink),
            onPressed: () => openExternal(Uri.parse(pick.url)),
          ),
          Row(
            children: [
              TextButton(onPressed: onDrop, child: const Text('Drop it')),
              const Spacer(),
              TextButton(
                onPressed: onOpenedPr,
                style: TextButton.styleFrom(foregroundColor: AppColors.commit),
                child: const Text('I opened the PR'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, this.child, this.last = false});

  final int number;
  final String text;
  final Widget? child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 8 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.surfaceRaised, shape: BoxShape.circle),
            child: Text('$number', style: AppText.small.copyWith(color: AppColors.textPrimary)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(text, style: AppText.body.copyWith(fontSize: 14)),
                ),
                if (child != null) ...[const SizedBox(height: 8), child!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyLine extends StatelessWidget {
  const _CopyLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: text));
          AppGlobals.showMessage('Copied. Paste it into the PR description.');
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: AppText.mono.copyWith(color: AppColors.commit),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.copy_rounded, size: 18, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A compact issue row for lists. Tapping it opens the full card.
class IssueRow extends ConsumerWidget {
  const IssueRow({super.key, required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Panel(
      padding: const EdgeInsets.all(14),
      radius: 16,
      onTap: () => showIssueSheet(context, ref, pick),
      child: Row(
        children: [
          UserAvatar(url: pick.ownerAvatarUrl, name: pick.owner, size: 36, square: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${pick.repoFullName}#${pick.number}',
                  style: AppText.mono.copyWith(fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  pick.title,
                  style: AppText.bodyStrong.copyWith(fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// What to show when there's no issue to offer.
class IssueEmptyCard extends ConsumerWidget {
  const IssueEmptyCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(issuePicksProvider);
    final isDemo = ref.watch(authProvider).isDemo;

    final String title;
    final String body;
    if (isDemo) {
      title = 'Issues are matched to you';
      body =
          'Sign in with GitHub and Codlingo finds open, unassigned issues in '
          'the languages you already write.';
    } else if (state.error != null) {
      title = "Couldn't load issues";
      body = state.error!;
    } else {
      title = "You've seen every pick for now";
      body =
          'Star a few projects you like on GitHub and new issues from them show up here. '
          'Or browse good first issues across GitHub.';
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Octicon(Octicons.issueOpened, size: 24, color: AppColors.issue),
          const SizedBox(height: 10),
          Text(title, style: AppText.heading),
          const SizedBox(height: 4),
          Text(body, style: AppText.caption),
          const SizedBox(height: 16),
          if (isDemo)
            ChunkyButton(
              label: 'Sign in with GitHub',
              onPressed: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            )
          else ...[
            ChunkyButton(
              label: state.error != null ? 'Try again' : 'Find new issues',
              isLoading: state.isLoading,
              onPressed: () => ref.read(issuePicksProvider.notifier).load(forceRefresh: true),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => openExternal(goodFirstIssueSearch),
                child: const Text('Browse good first issues on GitHub'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
