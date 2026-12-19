import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/quest_providers.dart';
import 'chunky_button.dart';
import 'quest_tile.dart';
import 'octicons.dart';

/// Collects every finished quest and celebrates what it paid.
Future<void> collectXp(BuildContext context, WidgetRef ref) async {
  final outcome = await ref.read(questsProvider.notifier).claimAll();
  if (!context.mounted) return;
  if (outcome == null) {
    final notice = ref.read(questsProvider).notice;
    if (notice != null) AppGlobals.showMessage(notice);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (_) => CelebrationSheet(outcome: outcome),
  );
}

class CelebrationSheet extends StatefulWidget {
  const CelebrationSheet({super.key, required this.outcome});

  final ClaimOutcome outcome;

  @override
  State<CelebrationSheet> createState() => _CelebrationSheetState();
}

class _CelebrationSheetState extends State<CelebrationSheet> {
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!MediaQuery.of(context).disableAnimations) _confetti.play();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outcome = widget.outcome;
    return SafeArea(
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: outcome.xpEarned),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder:
                      (context, value, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, color: AppColors.xp, size: 48),
                          Text(
                            '+$value XP',
                            style: AppText.display.copyWith(color: AppColors.xp, fontSize: 48),
                          ),
                        ],
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  outcome.leveledUp ? 'Level ${outcome.level}. You leveled up.' : 'Collected.',
                  style: AppText.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'That counts toward this week in the league.',
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                for (final quest in outcome.claimed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Octicon(questGlyph(quest.type), size: 18, color: questColor(quest.type)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(quest.title, style: AppText.bodyStrong)),
                        Text(
                          '+${quest.xpReward}',
                          style: AppText.number.copyWith(color: AppColors.xp),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                ChunkyButton(label: 'Keep going', onPressed: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            emissionFrequency: 0.06,
            numberOfParticles: 22,
            gravity: 0.3,
            shouldLoop: false,
            colors: const [
              AppColors.xp,
              AppColors.flame,
              AppColors.commit,
              AppColors.pullRequest,
              AppColors.review,
              AppColors.issue,
            ],
          ),
        ],
      ),
    );
  }
}
