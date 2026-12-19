import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// A shield in the league's metal with its initial on it.
class LeagueBadge extends StatelessWidget {
  const LeagueBadge({super.key, required this.tier, this.size = 44});

  final String tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forLeague(tier);
    return Semantics(
      label: '$tier league',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: size * 0.06,
              child: Icon(Icons.shield_rounded, size: size, color: AppColors.deepen(color, 0.45)),
            ),
            Icon(Icons.shield_rounded, size: size, color: color),
            Padding(
              padding: EdgeInsets.only(bottom: size * 0.08),
              child: Text(
                tier.isEmpty ? '?' : tier[0],
                style: AppText.heading.copyWith(
                  fontSize: size * 0.36,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
