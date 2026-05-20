import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/quest_entity.dart';
import 'package:google_fonts/google_fonts.dart';

class QuestCard extends StatelessWidget {
  final QuestEntity quest;
  final VoidCallback? onComplete;
  final VoidCallback? onTap;

  const QuestCard({
    super.key,
    required this.quest,
    this.onComplete,
    this.onTap,
  });

  IconData get _questTypeIcon {
    if (quest.isCompleted) return Icons.check_circle_outline;
    switch (quest.type) {
      case QuestType.commit:
        return Icons.terminal_rounded; 
      case QuestType.pullRequest:
        return Icons.merge_type_rounded;
      case QuestType.codeReview:
        return Icons.rate_review_rounded;
      case QuestType.issueFix:
        return Icons.bug_report_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = quest.isCompleted;
    final progressVal = isCompleted ? 1.0 : (quest.currentCount / quest.targetCount);
    final isPartiallyComplete = progressVal > 0 && !isCompleted;
    
    // Choose active color - neon green if active and progressed, dark green if completed, else primary
    final activeColor = isCompleted ? AppColors.primaryDark : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.backgroundCard.withValues(alpha: 0.6),
                border: Border.all(
                  color: isPartiallyComplete 
                      ? activeColor.withValues(alpha: 0.8)
                      : AppColors.backgroundCardLight.withValues(alpha: 0.8),
                  width: isPartiallyComplete ? 1.5 : 1,
                ),
                boxShadow: isPartiallyComplete
                    ? [
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.2),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Glowing Icon container
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            if (!isCompleted)
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.4),
                                blurRadius: 10,
                              ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            _questTypeIcon,
                            color: isCompleted ? AppColors.textSecondary : activeColor,
                            size: 26,
                            shadows: [
                              Shadow(
                                color: isCompleted ? Colors.transparent : activeColor.withValues(alpha: 0.8),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Quest Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              quest.title,
                              style: GoogleFonts.inter(
                                color: isCompleted
                                    ? AppColors.textSecondary
                                    : Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                if (!isCompleted)
                                  Text(
                                    '${(progressVal * 100).toInt()}%',
                                    style: GoogleFonts.spaceGrotesk(
                                      color: activeColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: activeColor.withValues(alpha: 0.8),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                  ),
                                const Spacer(),
                                Text(
                                  '${quest.xpReward} XP',
                                  style: GoogleFonts.spaceGrotesk(
                                    color: isCompleted ? AppColors.textSecondary : AppColors.purple,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                    shadows: isCompleted ? null : [
                                      Shadow(
                                        color: AppColors.purple.withValues(alpha: 0.8),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isCompleted) ...[
                    const SizedBox(height: 16),
                    // Neon Progress Bar
                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                      child: Stack(
                        children: [
                          FractionallySizedBox(
                            widthFactor: progressVal.clamp(0.0, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: activeColor,
                                borderRadius: BorderRadius.circular(3),
                                boxShadow: [
                                  if (isPartiallyComplete)
                                    BoxShadow(
                                      color: activeColor.withValues(alpha: 0.8),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
