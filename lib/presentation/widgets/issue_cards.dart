import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/issue_pick.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import 'buttons.dart';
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
        ? 'GitHub linked your pull request. Fix an issue is ready to collect.'
        : 'GitHub can take a few minutes to link the pull request. '
            'Fix an issue fills in when it does.',
  );
}

Future<void> confirmDropIssue(BuildContext context, WidgetRef ref) async {
  final drop = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('Drop this issue?'),
          content: const Text("It won't be suggested again. You'll get the next pick instead."),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep it'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: dialogContext.colors.danger),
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
    useRootNavigator: true,
    isScrollControlled: true,
    builder:
        (sheetContext) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: _IssueDetails(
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

// ── Pieces ─────────────────────────────────────────────────

class _OwnerAvatar extends StatelessWidget {
  const _OwnerAvatar({required this.pick, this.size = 30});

  final IssuePick pick;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fallback = Container(
      color: c.raised,
      alignment: Alignment.center,
      child: Text(
        pick.owner.isEmpty ? '?' : pick.owner[0].toUpperCase(),
        style: context.type.heading.copyWith(fontSize: size * 0.45),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: SizedBox.square(
        dimension: size,
        child: Image.network(
          pick.ownerAvatarUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}

class _RepoLine extends StatelessWidget {
  const _RepoLine({required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        _OwnerAvatar(pick: pick),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            pick.repoFullName,
            style: context.type.mono,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (pick.stars > 0) ...[
          const SizedBox(width: 8),
          Octicon(Octicons.starFill, size: 13, color: c.textMuted),
          const SizedBox(width: 4),
          Text(formatCompact(pick.stars), style: context.type.caption),
        ],
      ],
    );
  }
}

class _Tags extends StatelessWidget {
  const _Tags({required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final language = pick.language;
    bool friendly(String label) {
      final l = label.toLowerCase();
      return l.contains('good first') || l.contains('beginner') || l.contains('easy');
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final label in pick.labels.take(2))
          Tag(label, color: friendly(label) ? c.success : null),
        if (language != null && language.isNotEmpty) Tag(language),
        Tag('#${pick.number}', mono: true),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      hint: 'Opens the issue on GitHub',
      child: GestureDetector(
        onTap: () => openExternal(Uri.parse(pick.url)),
        child: Text(
          pick.title,
          style: context.type.heading.copyWith(fontSize: 19, height: 1.3, letterSpacing: -0.2),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _IssueDetails extends StatelessWidget {
  const _IssueDetails({required this.pick, required this.onStart, required this.onSkip});

  final IssuePick pick;
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RepoLine(pick: pick),
        const SizedBox(height: 14),
        _Title(pick: pick),
        const SizedBox(height: 12),
        _Tags(pick: pick),
        if (pick.matchReason.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(pick.matchReason, style: type.caption.copyWith(fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: AppButton(label: 'Start this issue', onPressed: onStart)),
            const SizedBox(width: 10),
            AppButton(label: 'Skip', tone: ButtonTone.secondary, expand: false, onPressed: onSkip),
          ],
        ),
      ],
    );
  }
}

// ── Cards ──────────────────────────────────────────────────

/// One recommended issue, with the choice to take it on or pass.
class IssuePickCard extends StatelessWidget {
  const IssuePickCard({super.key, required this.pick, required this.onStart, required this.onSkip});

  final IssuePick pick;
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return AppCard(child: _IssueDetails(pick: pick, onStart: onStart, onSkip: onSkip));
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
    final c = context.colors;
    final type = context.type;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RepoLine(pick: pick),
          const SizedBox(height: 14),
          _Title(pick: pick),
          if (startedAt != null) ...[
            const SizedBox(height: 6),
            Text('Started ${formatAgo(startedAt!)}', style: type.caption),
          ],
          const SizedBox(height: 20),
          const _Step(number: 1, text: "Comment on the issue to say you're working on it."),
          const _Step(number: 2, text: 'Fork the repo and make the fix on a new branch.'),
          _Step(
            number: 3,
            text: 'Open a pull request with this line in the description:',
            child: _CopyLine(text: pick.closingLine),
          ),
          const _Step(
            number: 4,
            text: 'Once GitHub links the pull request, Fix an issue is ready to collect.',
            last: true,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'Open the issue',
            leading: Octicon(Octicons.markGithub, size: 18, color: c.onAccent),
            onPressed: () => openExternal(Uri.parse(pick.url)),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              TextButton(
                onPressed: onDrop,
                style: TextButton.styleFrom(foregroundColor: c.textMuted),
                child: const Text('Drop it'),
              ),
              const Spacer(),
              TextButton(onPressed: onOpenedPr, child: const Text('I opened the pull request')),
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
    final c = context.colors;
    final type = context.type;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 4 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.raised, shape: BoxShape.circle),
            child: Text('$number', style: type.label.copyWith(color: c.text)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(text, style: type.body.copyWith(fontSize: 14, height: 1.4)),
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
    final c = context.colors;
    return Material(
      color: c.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: text));
          AppGlobals.showMessage('Copied. Paste it into the pull request description.');
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: context.type.mono.copyWith(color: c.success),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.copy_rounded, size: 17, color: c.textMuted, semanticLabel: 'Copy'),
            ],
          ),
        ),
      ),
    );
  }
}

/// A compact issue row for lists. Tapping it opens the full details.
class IssueRow extends ConsumerWidget {
  const IssueRow({super.key, required this.pick});

  final IssuePick pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.type;
    return InkWell(
      onTap: () => showIssueSheet(context, ref, pick),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            _OwnerAvatar(pick: pick, size: 34),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pick.title,
                    style: type.bodyStrong.copyWith(fontSize: 15),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${pick.repoFullName} #${pick.number}',
                    style: type.mono.copyWith(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: context.colors.textMuted),
          ],
        ),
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
    final type = context.type;

    final String title;
    final String body;
    if (isDemo) {
      title = 'Issues matched to you';
      body =
          'Sign in with GitHub and Codlingo finds open, unassigned issues in '
          'the languages you already write.';
    } else if (state.error != null) {
      title = "Couldn't load issues";
      body = state.error!;
    } else {
      title = "You've seen every pick for now";
      body =
          'Star a few projects you like on GitHub and new issues from them show up here, '
          'or browse good first issues across GitHub.';
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: type.heading),
          const SizedBox(height: 4),
          Text(body, style: type.body.copyWith(fontSize: 14)),
          const SizedBox(height: 16),
          if (isDemo) ...[
            AppButton(
              label: 'Sign in with GitHub',
              onPressed: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
            const SizedBox(height: 8),
          ] else ...[
            AppButton(
              label: state.error != null ? 'Try again' : 'Find new issues',
              tone: ButtonTone.secondary,
              isLoading: state.isLoading,
              onPressed: () => ref.read(issuePicksProvider.notifier).load(forceRefresh: true),
            ),
            Center(
              child: TextButton(
                onPressed: () => openExternal(goodFirstIssueSearch),
                child: const Text('Browse good first issues'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
