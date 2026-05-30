import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/quest_entity.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class QuestCard extends StatelessWidget {
  final QuestEntity quest;
  final VoidCallback? onComplete;
  final VoidCallback? onTap;
  final bool isLoadingRecommendation;

  const QuestCard({
    super.key,
    required this.quest,
    this.onComplete,
    this.onTap,
    this.isLoadingRecommendation = false,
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
    return AppColors.primary; // Neon Green for all quest types for consistent game vibe
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = quest.isCompleted;
    final progressVal = isCompleted ? 1.0 : (quest.currentCount / quest.targetCount);
    final isPartiallyComplete = progressVal > 0 && !isCompleted;
    
    final activeColor = isCompleted ? _questPrimaryColor.withValues(alpha: 0.4) : _questPrimaryColor;
    final textColor = isCompleted ? AppColors.textSecondary.withValues(alpha: 0.6) : Colors.white;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF141414), // Deep dark background
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF2A2A2A),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A2620), // Dark green hue for the box
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      _questTypeIcon,
                      color: activeColor,
                      size: 22,
                    ),
                  ),
                ),
                Text(
                  '+${quest.xpReward} XP',
                  style: GoogleFonts.spaceGrotesk(
                    color: activeColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    shadows: [
                      Shadow(
                        color: activeColor.withValues(alpha: 0.4),
                        blurRadius: 10,
                      )
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              quest.title,
              style: GoogleFonts.inter(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            if (!isCompleted) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'PROGRESS',
                    style: GoogleFonts.spaceGrotesk(
                      color: const Color(0xFF707070),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    '${(progressVal * 100).toInt()}%',
                    style: GoogleFonts.spaceGrotesk(
                      color: const Color(0xFF707070),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 8,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF242424),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progressVal.clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: activeColor,
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: [
                            if (isPartiallyComplete)
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.6),
                                blurRadius: 12,
                                spreadRadius: -2,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.history,
                        size: 14,
                        color: const Color(0xFF5A7265),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'LAST UPDATED: recently',
                        style: GoogleFonts.spaceGrotesk(
                          color: const Color(0xFF5A7265),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (quest.actionUrl != null) ...[ 
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () async {
                      final uri = Uri.parse(quest.actionUrl!);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _questPrimaryColor.withValues(alpha: 0.4), width: 1.5),
                      backgroundColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                    child: Text(
                      'GO TO REPO',
                      style: GoogleFonts.spaceGrotesk(
                        color: _questPrimaryColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ] else if (isLoadingRecommendation && (quest.type == QuestType.pullRequest || quest.type == QuestType.issueFix)) ...[
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: null, // Disabled while loading
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFF2A2A2A), width: 1.5),
                      backgroundColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: const Color(0xFF5A7265),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'FINDING REPO...',
                          style: GoogleFonts.spaceGrotesk(
                            color: const Color(0xFF5A7265),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
// codelingo-179
