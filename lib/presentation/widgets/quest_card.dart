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

  Color get _questPrimaryColor {
    switch (quest.type) {
      case QuestType.commit:
        return AppColors.primary; // Neon Green
      case QuestType.pullRequest:
        return AppColors.purple; // Neon Purple
      case QuestType.codeReview:
      case QuestType.issueFix:
        return AppColors.info; // Neon Cyan
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = quest.isCompleted;
    final progressVal = isCompleted ? 1.0 : (quest.currentCount / quest.targetCount);
    final isPartiallyComplete = progressVal > 0 && !isCompleted;
    
    // Choose active color natively
    final activeColor = isCompleted ? _questPrimaryColor.withValues(alpha: 0.4) : _questPrimaryColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65), // Deep dark glassmorphism
                border: Border.all(
                  color: isCompleted 
                      ? Colors.white.withValues(alpha: 0.05)
                      : activeColor.withValues(alpha: 0.5),
                  width: isCompleted ? 1 : 1.5,
                ),
                boxShadow: isPartiallyComplete || !isCompleted
                    ? [
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.15),
                          blurRadius: 30,
                          spreadRadius: -5,
                        ),
                        // Inner glow illusion
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.05),
                          blurRadius: 10,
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
                                    ? AppColors.textSecondary.withValues(alpha: 0.6)
                                    : Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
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
                                    '+${quest.xpReward} XP',
                                    style: GoogleFonts.spaceGrotesk(
                                      color: isCompleted ? AppColors.textSecondary.withValues(alpha: 0.5) : activeColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      shadows: isCompleted ? null : [
                                        Shadow(
                                          color: activeColor.withValues(alpha: 0.8),
                                          blurRadius: 15,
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
                      height: 8,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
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
