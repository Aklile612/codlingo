import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A thin rounded progress bar that animates to its value.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({super.key, required this.value, this.color, this.height = 8});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(height);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        height: height,
        color: c.raised,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder:
              (context, progress, _) => FractionallySizedBox(
                widthFactor: progress,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: color ?? c.accent, borderRadius: radius),
                  child: const SizedBox.expand(),
                ),
              ),
        ),
      ),
    );
  }
}
