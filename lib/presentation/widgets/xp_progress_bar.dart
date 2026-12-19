import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A thick rounded progress bar with a highlight along the top, the kind you
/// want to see fill up.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.value,
    this.color = AppColors.xp,
    this.height = 12,
    this.trackColor = AppColors.surfaceRaised,
  });

  final double value;
  final Color color;
  final double height;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(color: trackColor, borderRadius: BorderRadius.circular(height)),
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: clamped),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) {
          if (progress <= 0) return const SizedBox.shrink();
          return FractionallySizedBox(
            widthFactor: progress,
            child: Container(
              constraints: BoxConstraints(minWidth: height),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
              alignment: Alignment.topCenter,
              padding: EdgeInsets.fromLTRB(height * 0.4, height * 0.2, height * 0.4, 0),
              child: Container(
                height: height * 0.22,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
