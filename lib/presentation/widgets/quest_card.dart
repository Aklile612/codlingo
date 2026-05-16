import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/quest_entity.dart';

class QuestCard extends StatefulWidget {
  final QuestEntity quest;
  final VoidCallback? onComplete;
  final VoidCallback? onTap;

  const QuestCard({
    super.key,
    required this.quest,
    this.onComplete,
    this.onTap,
  });

  @override
  State<QuestCard> createState() => _QuestCardState();
}

class _QuestCardState extends State<QuestCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _checkController;
  late Animation<double> _checkAnimation;

  @override
  void initState() {
    super.initState();
    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _checkAnimation = CurvedAnimation(
      parent: _checkController,
      curve: Curves.elasticOut,
    );
    if (widget.quest.isCompleted) {
      _checkController.forward();
    }
  }

  @override
  void didUpdateWidget(QuestCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.quest.isCompleted && widget.quest.isCompleted) {
      _checkController.forward();
    }
  }

  @override
  void dispose() {
    _checkController.dispose();
    super.dispose();
  }

  Color get _questTypeColor {
    switch (widget.quest.type) {
      case QuestType.commit:
        return AppColors.primary;
      case QuestType.pullRequest:
        return AppColors.xpBlue;
      case QuestType.codeReview:
        return AppColors.purple;
      case QuestType.issueFix:
        return AppColors.streakOrange;
    }
  }

  IconData get _questTypeIcon {
    switch (widget.quest.type) {
      case QuestType.commit:
        return Icons.code;
      case QuestType.pullRequest:
        return Icons.merge_type;
      case QuestType.codeReview:
        return Icons.rate_review;
      case QuestType.issueFix:
        return Icons.bug_report;
    }
  }

  Color get _difficultyColor {
    switch (widget.quest.difficulty) {
      case QuestDifficulty.easy:
        return AppColors.primary;
      case QuestDifficulty.medium:
        return AppColors.streakOrange;
      case QuestDifficulty.hard:
        return AppColors.heartRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = widget.quest.isCompleted;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isCompleted
              ? _questTypeColor.withValues(alpha: 0.08)
              : AppColors.backgroundCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isCompleted
                ? _questTypeColor.withValues(alpha: 0.3)
                : AppColors.backgroundCardLight,
            width: isCompleted ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isCompleted
                  ? _questTypeColor.withValues(alpha: 0.1)
                  : Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Quest type icon
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _questTypeColor.withValues(alpha: 0.2),
                    _questTypeColor.withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _questTypeColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(
                  _questTypeIcon,
                  color: _questTypeColor,
                  size: 24,
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Quest details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.quest.title,
                          style: TextStyle(
                            color: isCompleted
                                ? AppColors.textTertiary
                                : AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            decoration: isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _difficultyColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.quest.difficultyLabel,
                          style: TextStyle(
                            color: _difficultyColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.quest.description,
                    style: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      // XP reward
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.xpBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bolt,
                              color: AppColors.xpBlue,
                              size: 14,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '+${widget.quest.xpReward} XP',
                              style: const TextStyle(
                                color: AppColors.xpBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Progress
                      if (!isCompleted)
                        Text(
                          '${widget.quest.currentCount}/${widget.quest.targetCount}',
                          style: const TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Completion button
            GestureDetector(
              onTap: isCompleted ? null : widget.onComplete,
              child: ScaleTransition(
                scale: isCompleted
                    ? _checkAnimation
                    : const AlwaysStoppedAnimation(1.0),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted
                        ? _questTypeColor
                        : Colors.transparent,
                    border: Border.all(
                      color: isCompleted
                          ? _questTypeColor
                          : AppColors.textTertiary.withValues(alpha: 0.3),
                      width: 2.5,
                    ),
                    boxShadow: isCompleted
                        ? [
                            BoxShadow(
                              color: _questTypeColor.withValues(alpha: 0.4),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: isCompleted
                      ? const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 20,
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
