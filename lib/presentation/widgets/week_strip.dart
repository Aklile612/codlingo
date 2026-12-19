import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/services/gamification_service.dart';
import 'octicons.dart';

/// Monday to Sunday. A lit flame for each day you shipped, an open ring for
/// today if it's still to play for.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.days, this.size = 40});

  final List<DayActivity> days;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [for (final day in days) _Day(day: day, size: size)],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.size});

  final DayActivity day;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = DateFormat.E().format(day.date).substring(0, 1);
    final Widget mark;

    if (day.isActive) {
      mark = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.flame,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: AppColors.deepen(AppColors.flame), offset: const Offset(0, 3)),
          ],
        ),
        alignment: Alignment.center,
        child: Octicon(Octicons.flame, size: size * 0.5, color: AppColors.ink),
      );
    } else if (day.isToday) {
      mark = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.flame, width: 2.5),
        ),
        alignment: Alignment.center,
        child: Octicon(
          Octicons.flame,
          size: size * 0.45,
          color: AppColors.flame.withValues(alpha: 0.45),
        ),
      );
    } else {
      mark = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: day.isFuture ? Colors.transparent : AppColors.surface,
          shape: BoxShape.circle,
          border: day.isFuture ? Border.all(color: AppColors.line, width: 1.5) : null,
        ),
      );
    }

    final status =
        day.isActive
            ? '${day.contributions} contributions'
            : day.isToday
            ? 'nothing yet today'
            : day.isFuture
            ? 'still to come'
            : 'no contributions';

    return Semantics(
      label: '${DateFormat.EEEE().format(day.date)}, $status',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            letter,
            style: AppText.small.copyWith(
              color: day.isToday ? AppColors.textPrimary : AppColors.textMuted,
              fontWeight: day.isToday ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(height: size + 3, child: mark),
        ],
      ),
    );
  }
}
