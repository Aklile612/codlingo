import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/quest_entity.dart';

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
        return Icons.commit; // Similar to layout icon
      case QuestType.pullRequest:
        return Icons.merge_type;
      case QuestType.codeReview:
        return Icons.rate_review;
      case QuestType.issueFix:
        return Icons.bug_report;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = quest.isCompleted;
    final progressVal = isCompleted ? 1.0 : (quest.currentCount / quest.targetCount);
    final isPartiallyComplete = progressVal > 0 && !isCompleted;
    
    // Choose active color - neon green if active and progressed, purple if completed, else primary
    final activeColor = isCompleted ? AppColors.purple : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.backgroundCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.backgroundCardLight.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Icon container
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? AppColors.purple.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      _questTypeIcon,
                      color: activeColor,
                      size: 24,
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
                        style: TextStyle(
                          color: isCompleted
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (!isCompleted)
                            Text(
                              '${(progressVal * 100).toInt()}%',
                              style: TextStyle(
                                color: activeColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            )
                          else
                            Text(
                              '${quest.currentCount}/${quest.targetCount}',
                              style: TextStyle(
                                color: activeColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          const SizedBox(width: 8),
                          Text(
                            '•',
                            style: TextStyle(
                              color: activeColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${quest.xpReward} XP',
                            style: TextStyle(
                              color: activeColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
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
              // Progress Bar
              Stack(
                children: [
                  Container(
                    height: 4,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: progressVal.clamp(0.0, 1.0),
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(2),
                        boxShadow: [
                          if (isPartiallyComplete)
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.5),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
