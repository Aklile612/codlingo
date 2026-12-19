import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/quest_providers.dart';
import 'buttons.dart';
import 'octicons.dart';
import 'quest_tile.dart';

/// Collects every finished quest and shows what it paid.
Future<void> collectXp(BuildContext context, WidgetRef ref) async {
  final outcome = await ref.read(questsProvider.notifier).claimAll();
  if (!context.mounted) return;
  if (outcome == null) {
    final notice = ref.read(questsProvider).notice;
    if (notice != null) AppGlobals.showMessage(notice);
    return;
  }
  HapticFeedback.mediumImpact();
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => CelebrationSheet(outcome: outcome),
  );
}

class CelebrationSheet extends StatelessWidget {
  const CelebrationSheet({super.key, required this.outcome});

  final ClaimOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final still = MediaQuery.of(context).disableAnimations;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: still ? outcome.xpEarned : 0, end: outcome.xpEarned),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder:
                  (context, value, _) => Text(
                    '+$value XP',
                    textAlign: TextAlign.center,
                    style: type.display.copyWith(
                      fontSize: 44,
                      color: c.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              outcome.leveledUp ? 'You reached level ${outcome.level}' : 'Collected',
              style: type.title,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'It counts toward this week in the league.',
              style: type.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            for (final quest in outcome.claimed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Octicon(questGlyph(quest.type), size: 16, color: questColor(c, quest.type)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(quest.title, style: type.bodyStrong)),
                    Text('+${quest.xpReward}', style: type.number.copyWith(color: c.textMuted)),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            AppButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }
}
