import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class LeagueBadge extends StatelessWidget {
  final String tier;
  final double size;
  final bool showLabel;

  const LeagueBadge({
    super.key,
    required this.tier,
    this.size = 48,
    this.showLabel = false,
  });

  Color get _tierColor {
    switch (tier.toLowerCase()) {
      case 'diamond':
        return AppColors.leagueDiamond;
      case 'gold':
        return AppColors.leagueGold;
      case 'silver':
        return AppColors.leagueSilver;
      default:
        return AppColors.leagueBronze;
    }
  }

  IconData get _tierIcon {
    switch (tier.toLowerCase()) {
      case 'diamond':
        return Icons.diamond;
      case 'gold':
        return Icons.emoji_events;
      case 'silver':
        return Icons.military_tech;
      default:
        return Icons.shield;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                _tierColor.withValues(alpha: 0.3),
                _tierColor.withValues(alpha: 0.05),
              ],
              radius: 1.0,
            ),
            border: Border.all(
              color: _tierColor.withValues(alpha: 0.5),
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: _tierColor.withValues(alpha: 0.3),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Icon(
            _tierIcon,
            color: _tierColor,
            size: size * 0.5,
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 6),
          Text(
            tier,
            style: TextStyle(
              color: _tierColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}
// codelingo-45
// codelingo-169
