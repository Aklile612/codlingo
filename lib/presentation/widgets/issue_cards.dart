import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/issue_pick.dart';
import '../../domain/entities/issue_track.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import 'buttons.dart';
import 'common.dart';
import 'octicons.dart';

final Uri helpWantedSearch = Uri.https('github.com', '/issues', {
  'q': 'is:open is:issue label:"help wanted" no:assignee -linked:pr',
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

/// Clears the started issue once its fix is merged, and checks whether the
/// merge already counts toward Get a fix merged.
Future<void> finishMergedIssue(WidgetRef ref) async {
  // Read everything up front: this card is gone once the issue is cleared.
  final issues = ref.read(issuePicksProvider.notifier);
  final quests = ref.read(questsProvider.notifier);
  await issues.finish();
  await quests.refresh();
  AppGlobals.showMessage(
    quests.isClaimable('weekly_merged_fix')
        ? 'Nice work. Get a fix merged is ready to collect.'
        : "Nice work. Get a fix merged fills in once GitHub's search catches up, "
            'usually within a few minutes.',
  );
}

/// Clears an issue that someone else closed, without asking.
Future<void> releaseIssue(WidgetRef ref) async {
  await ref.read(issuePicksProvider.notifier).drop();
  AppGlobals.showMessage("It's off your list. Your next pick is ready.");
}

/// Re-reads the started issue from GitHub, for when the user just opened a
/// pull request and doesn't want to wait.
Future<void> checkIssueTrack(WidgetRef ref, IssuePick pick) async {
  ref.invalidate(issueTrackProvider);
  try {
    final track = await ref.read(issueTrackProvider.future);
    if (track == null || track.stage == FixStage.working) {
      AppGlobals.showMessage(
        'No pull request of yours mentions ${pick.repoFullName}#${pick.number} yet. '
        'Put "${pick.closingLine}" in its description.',
      );
    }
  } catch (_) {
    AppGlobals.showMessage("Couldn't reach GitHub. Check your connection and try again.");
  }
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
  const _OwnerAvatar({required this.owner, this.size = 30});

  final String owner;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fallback = Container(
      color: c.raised,
      alignment: Alignment.center,
      child: Text(
        owner.isEmpty ? '?' : owner[0].toUpperCase(),
        style: context.type.heading.copyWith(fontSize: size * 0.45),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: SizedBox.square(
        dimension: size,
        child: Image.network(
          'https://github.com/$owner.png?size=96',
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
        _OwnerAvatar(owner: pick.owner),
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

  static const _kindNames = {
    'bug': 'Bug',
    'feature': 'Feature',
    'docs': 'Docs',
    'tests': 'Tests',
    'cleanup': 'Cleanup',
  };

  // Label words that only repeat the kind tag.
  static const _kindWords = {
    'bug': ['bug'],
    'feature': ['feature', 'enhancement', 'improvement'],
    'docs': ['doc', 'readme'],
    'tests': ['test'],
    'cleanup': ['refactor', 'cleanup', 'chore'],
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final language = pick.language;
    final kindName = _kindNames[pick.kind];
    final kindColor = switch (pick.kind) {
      'bug' => c.danger,
      'feature' => c.pullRequest,
      'docs' => c.review,
      'tests' => c.commit,
      _ => null,
    };
    bool friendly(String label) {
      final l = label.toLowerCase();
      return l.contains('good first') ||
          l.contains('help wanted') ||
          l.contains('beginner') ||
          l.contains('easy');
    }

    final repeats = _kindWords[pick.kind] ?? const <String>[];
    final labels = pick.labels
        .where((label) => !repeats.any((word) => label.toLowerCase().contains(word)))
        .take(2);

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (kindName != null) Tag(kindName, color: kindColor),
        for (final label in labels) Tag(label, color: friendly(label) ? c.success : null),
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
    final reason = [pick.why, pick.matchReason].where((text) => text.isNotEmpty).join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RepoLine(pick: pick),
        const SizedBox(height: 14),
        _Title(pick: pick),
        const SizedBox(height: 12),
        _Tags(pick: pick),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(reason, style: type.caption.copyWith(fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: pick.suggestedAction.isNotEmpty ? pick.suggestedAction : 'Start this issue',
                onPressed: onStart,
              ),
            ),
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

/// The issue the user is working on, followed on GitHub from the first
/// pull request to the merge.
class StartedIssueCard extends ConsumerWidget {
  const StartedIssueCard({super.key, required this.pick, required this.startedAt});

  final IssuePick pick;
  final DateTime? startedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final type = context.type;
    final trackValue = ref.watch(issueTrackProvider);
    final fetched = trackValue.valueOrNull;
    // A result for an issue the user has since dropped is never shown.
    final track = fetched != null && fetched.issueUrl == pick.url ? fetched : null;
    final stage = track?.stage ?? FixStage.working;
    final pr = track?.pullRequest;

    Widget primary(String label, VoidCallback onPressed, {String? glyph}) => AppButton(
      label: label,
      leading: glyph == null ? null : Octicon(glyph, size: 18, color: c.onAccent),
      onPressed: onPressed,
    );
    final openIssue = primary(
      'Open the issue',
      () => openExternal(Uri.parse(pick.url)),
      glyph: Octicons.markGithub,
    );
    final openPr =
        pr == null
            ? openIssue
            : primary(
              'Open pull request #${pr.number}',
              () => openExternal(Uri.parse(pr.url)),
              glyph: Octicons.pullRequest,
            );
    final dropButton = TextButton(
      onPressed: () => confirmDropIssue(context, ref),
      style: TextButton.styleFrom(foregroundColor: c.textMuted),
      child: const Text('Drop it'),
    );

    final List<Widget> body;
    switch (stage) {
      case FixStage.working:
        body = [
          if (track?.assignedToSomeoneElse ?? false) ...[
            _StageNote(
              color: c.issue,
              text:
                  'Someone else was just assigned to this issue. Check it before you go '
                  'further.',
            ),
            const SizedBox(height: 16),
          ],
          const _Step(number: 1, text: "Comment on the issue to say you're working on it."),
          const _Step(number: 2, text: 'Fork the repo and make the fix on a new branch.'),
          _Step(
            number: 3,
            text: 'Open a pull request with this line in the description:',
            child: _CopyLine(text: pick.closingLine),
          ),
          const _Step(
            number: 4,
            text: 'Codlingo spots the pull request on its own and follows it to the merge.',
            last: true,
          ),
          const SizedBox(height: 10),
          openIssue,
          const SizedBox(height: 2),
          Row(
            children: [
              dropButton,
              const Spacer(),
              TextButton(
                onPressed: trackValue.isLoading ? null : () => checkIssueTrack(ref, pick),
                child: Text(trackValue.isLoading ? 'Checking GitHub' : 'I opened a pull request'),
              ),
            ],
          ),
        ];
      case FixStage.draft:
        body = [
          _StageNote(
            text: 'Pull request #${pr!.number} is a draft.',
            detail: 'Mark it ready for review when the fix is done.',
          ),
          const SizedBox(height: 18),
          openPr,
          Row(children: [dropButton]),
        ];
      case FixStage.inReview:
        body = [
          _StageNote(
            text: 'Pull request #${pr!.number} is waiting for a review.',
            detail:
                'Maintainers often take a few days. Codlingo checks again whenever you '
                'open the app.',
          ),
          const SizedBox(height: 18),
          openPr,
          Row(children: [dropButton]),
        ];
      case FixStage.changesRequested:
        body = [
          _StageNote(
            color: c.issue,
            text: 'A reviewer asked for changes on #${pr!.number}.',
            detail: 'Push them to the same branch and reply to the review.',
          ),
          const SizedBox(height: 18),
          openPr,
          Row(children: [dropButton]),
        ];
      case FixStage.approved:
        body = [
          _StageNote(
            color: c.success,
            text: 'Pull request #${pr!.number} is approved.',
            detail: 'A maintainer can merge it now.',
          ),
          const SizedBox(height: 18),
          openPr,
          Row(children: [dropButton]),
        ];
      case FixStage.merged:
        body = [
          _StageNote(
            color: c.xp,
            text: 'Merged. You fixed #${pick.number}.',
            detail: 'That counts toward Get a fix merged, worth 200 XP this week.',
          ),
          const SizedBox(height: 18),
          primary('Finish', () => finishMergedIssue(ref)),
          const SizedBox(height: 8),
        ];
      case FixStage.prClosed:
        body = [
          _StageNote(
            color: c.danger,
            text: 'Pull request #${pr!.number} was closed without being merged.',
            detail: 'Open a new one, or drop this issue and take your next pick.',
          ),
          const SizedBox(height: 18),
          openPr,
          Row(children: [dropButton]),
        ];
      case FixStage.closedByOthers:
        body = [
          _StageNote(
            color: c.textSecondary,
            text: 'This issue was closed.',
            detail: "It wasn't by a pull request of yours, so it's off your list.",
          ),
          const SizedBox(height: 18),
          primary('Take my next pick', () => releaseIssue(ref)),
          const SizedBox(height: 8),
        ];
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RepoLine(pick: pick),
          const SizedBox(height: 14),
          _Title(pick: pick),
          if (startedAt != null) ...[
            const SizedBox(height: 6),
            Text('Started ${formatAgo(startedAt!)}', style: type.caption),
          ],
          const SizedBox(height: 18),
          FixProgress(stepsDone: track?.stepsDone ?? 1, stage: stage),
          const SizedBox(height: 20),
          ...body,
        ],
      ),
    );
  }
}

/// Four steps from starting an issue to a merged fix.
class FixProgress extends StatelessWidget {
  const FixProgress({super.key, required this.stepsDone, required this.stage});

  final int stepsDone;
  final FixStage stage;

  static const _labels = ['Started', 'PR open', 'Reviewed', 'Merged'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final merged = stage == FixStage.merged;
    final fill = merged ? c.xp : c.accent;
    return Semantics(
      label: '${_labels[stepsDone - 1]}, step $stepsDone of 4',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < stepsDone ? fill : c.raised,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Text(
                    _labels[i],
                    textAlign: TextAlign.center,
                    style: type.label.copyWith(
                      fontSize: 11,
                      color: i < stepsDone ? c.text : c.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What's happening with the fix, in one line plus an optional hint.
class _StageNote extends StatelessWidget {
  const _StageNote({required this.text, this.detail, this.color});

  final String text;
  final String? detail;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 4,
            margin: const EdgeInsets.only(right: 12, top: 2, bottom: 2),
            decoration: BoxDecoration(
              color: color ?? c.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: type.bodyStrong),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(detail!, style: type.body.copyWith(fontSize: 14, height: 1.4)),
                ],
              ],
            ),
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
            _OwnerAvatar(owner: pick.owner, size: 34),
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
          'open source projects that write the languages you do and merge outside pull requests.';
    } else if (state.error != null) {
      title = "Couldn't load issues";
      body = state.error!;
    } else {
      title = "You've seen every pick for now";
      body =
          'Star a few projects you like on GitHub and new issues from them show up here, '
          'or browse help wanted issues across GitHub.';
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
                onPressed: () => openExternal(helpWantedSearch),
                child: const Text('Browse help wanted issues'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
