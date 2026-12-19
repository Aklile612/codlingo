import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A row of hearts: full ones for what you have, outlines for what you lost.
class HeartsRow extends StatelessWidget {
  const HeartsRow({super.key, required this.hearts, required this.maxHearts, this.size = 22});

  final int hearts;
  final int maxHearts;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$hearts of $maxHearts hearts',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < maxHearts; i++)
            Padding(
              padding: EdgeInsets.only(right: i == maxHearts - 1 ? 0 : 4),
              child: Icon(
                i < hearts ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: size,
                color: i < hearts ? AppColors.heart : AppColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}
