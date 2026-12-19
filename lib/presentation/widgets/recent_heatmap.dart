import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/services/gamification_service.dart';

/// The last few weeks of the contribution graph, stretched to fill the
/// width. One column per week, Monday at the top, today outlined.
class RecentHeatmap extends StatelessWidget {
  const RecentHeatmap({super.key, required this.counts, this.weeks = 18, this.gap = 4});

  final Map<String, int> counts;
  final int weeks;
  final double gap;

  /// Monday of the first column.
  static DateTime startFor(int weeks, DateTime today) =>
      DateTime(today.year, today.month, today.day - (today.weekday - 1) - (weeks - 1) * 7);

  /// Contributions shown in the grid.
  static int total(Map<String, int> counts, int weeks, [DateTime? now]) {
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    final start = startFor(weeks, today);
    var sum = 0;
    for (var d = start; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
      sum += counts[GamificationService.dateKey(d)] ?? 0;
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth - gap * (weeks - 1)) / weeks;
        final height = cell * 7 + gap * 6;
        return Semantics(
          label: '${total(counts, weeks, now)} contributions in the last $weeks weeks',
          excludeSemantics: true,
          child: CustomPaint(
            size: Size(constraints.maxWidth, height),
            painter: _GridPainter(
              counts: counts,
              start: startFor(weeks, today),
              today: today,
              weeks: weeks,
              cell: cell,
              gap: gap,
              scale: c.heat,
              ring: c.text,
            ),
          ),
        );
      },
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.counts,
    required this.start,
    required this.today,
    required this.weeks,
    required this.cell,
    required this.gap,
    required this.scale,
    required this.ring,
  });

  final Map<String, int> counts;
  final DateTime start;
  final DateTime today;
  final int weeks;
  final double cell;
  final double gap;
  final List<Color> scale;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    var maxCount = 0;
    for (var i = 0; i < weeks * 7; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      if (day.isAfter(today)) break;
      maxCount = math.max(maxCount, counts[GamificationService.dateKey(day)] ?? 0);
    }

    final paint = Paint();
    final radius = Radius.circular(math.min(4, cell * 0.25));
    for (var week = 0; week < weeks; week++) {
      for (var weekday = 0; weekday < 7; weekday++) {
        final day = DateTime(start.year, start.month, start.day + week * 7 + weekday);
        if (day.isAfter(today)) continue;
        final count = counts[GamificationService.dateKey(day)] ?? 0;
        final level = count <= 0 || maxCount <= 0 ? 0 : (count / maxCount * 4).ceil().clamp(1, 4);
        final rect = Rect.fromLTWH(week * (cell + gap), weekday * (cell + gap), cell, cell);
        paint
          ..style = PaintingStyle.fill
          ..color = scale[level];
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
        if (day == today) {
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ring.withValues(alpha: 0.75);
          canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.75), radius), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.counts != counts || old.today != today || old.cell != cell || old.scale != scale;
}
