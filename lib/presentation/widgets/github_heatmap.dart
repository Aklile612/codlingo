import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/theme/app_theme.dart';
import '../../domain/services/gamification_service.dart';
import 'common.dart';

/// The last year of contributions, laid out like the graph on a GitHub
/// profile: one column per week, Sunday at the top.
class GitHubHeatmap extends StatelessWidget {
  const GitHubHeatmap({
    super.key,
    required this.counts,
    this.weeks = 53,
    this.cell = 12,
    this.gap = 3,
    this.showSummary = true,
  });

  final Map<String, int> counts;
  final int weeks;
  final double cell;
  final double gap;
  final bool showSummary;

  static const double _monthRow = 18;
  static const double _dayColumn = 30;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Sunday of the current week, then back (weeks - 1) more.
    final thisSunday = DateTime(today.year, today.month, today.day - (today.weekday % 7));
    final start = DateTime(thisSunday.year, thisSunday.month, thisSunday.day - (weeks - 1) * 7);

    var total = 0;
    var maxCount = 0;
    for (var i = 0; i <= today.difference(start).inDays + 1; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      if (day.isAfter(today)) break;
      final count = counts[GamificationService.dateKey(day)] ?? 0;
      total += count;
      maxCount = math.max(maxCount, count);
    }

    final c = context.colors;
    final small = context.type.label.copyWith(fontSize: 10, fontWeight: FontWeight.w500);
    final gridHeight = 7 * cell + 6 * gap;
    final gridWidth = weeks * cell + (weeks - 1) * gap;

    return Semantics(
      label: '$total contributions in the last year',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _dayColumn,
                height: _monthRow + gridHeight,
                child: Stack(
                  children: [
                    for (final row in const [1, 3, 5])
                      Positioned(
                        top: _monthRow + row * (cell + gap) - 1,
                        left: 0,
                        child: Text(
                          // Rows run Sunday (0) to Saturday (6).
                          const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][row],
                          style: small,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: CustomPaint(
                    size: Size(gridWidth, _monthRow + gridHeight),
                    painter: _HeatmapPainter(
                      counts: counts,
                      start: start,
                      today: today,
                      weeks: weeks,
                      cell: cell,
                      gap: gap,
                      maxCount: maxCount,
                      topOffset: _monthRow,
                      labelStyle: small,
                      scale: c.heat,
                      todayRing: c.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (showSummary) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text('${formatCount(total)} contributions', style: context.type.caption),
                ),
                Text('Less', style: small),
                const SizedBox(width: 4),
                for (final color in c.heat)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                const SizedBox(width: 4),
                Text('More', style: small),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter({
    required this.counts,
    required this.start,
    required this.today,
    required this.weeks,
    required this.cell,
    required this.gap,
    required this.maxCount,
    required this.topOffset,
    required this.labelStyle,
    required this.scale,
    required this.todayRing,
  });

  final Map<String, int> counts;
  final DateTime start;
  final DateTime today;
  final int weeks;
  final double cell;
  final double gap;
  final int maxCount;
  final double topOffset;
  final TextStyle labelStyle;
  final List<Color> scale;
  final Color todayRing;

  int _level(int count) {
    if (count <= 0 || maxCount <= 0) return 0;
    return (count / maxCount * 4).ceil().clamp(1, 4);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final radius = Radius.circular(cell * 0.22);
    final monthFormat = DateFormat.MMM();
    var lastMonth = -1;
    var lastLabelRight = -100.0;

    for (var week = 0; week < weeks; week++) {
      final x = week * (cell + gap);
      final weekStart = DateTime(start.year, start.month, start.day + week * 7);

      // Label a column when a new month begins in it, if there's room.
      if (weekStart.month != lastMonth) {
        lastMonth = weekStart.month;
        if (week > 0 || weekStart.day <= 7) {
          final painter = TextPainter(
            text: TextSpan(text: monthFormat.format(weekStart), style: labelStyle),
            textDirection: TextDirection.ltr,
          )..layout();
          if (x >= lastLabelRight + 4 && x + painter.width <= size.width) {
            painter.paint(canvas, Offset(x, 0));
            lastLabelRight = x + painter.width;
          }
        }
      }

      for (var weekday = 0; weekday < 7; weekday++) {
        final day = DateTime(weekStart.year, weekStart.month, weekStart.day + weekday);
        if (day.isAfter(today)) break;
        final count = counts[GamificationService.dateKey(day)] ?? 0;
        paint.color = scale[_level(count)];
        final rect = Rect.fromLTWH(x, topOffset + weekday * (cell + gap), cell, cell);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
        if (day == today) {
          final ring =
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = todayRing.withValues(alpha: 0.7);
          canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.75), radius), ring);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.counts != counts ||
      old.today != today ||
      old.maxCount != maxCount ||
      old.scale != scale ||
      old.labelStyle != labelStyle;
}
