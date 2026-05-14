import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class ContributionHeatmap extends StatelessWidget {
  final Map<DateTime, int> contributions;
  final int weeks;

  const ContributionHeatmap({
    super.key,
    required this.contributions,
    this.weeks = 20,
  });

  Color _getColor(int count) {
    if (count == 0) return AppColors.heatmapEmpty;
    if (count <= 2) return AppColors.heatmapLevel1;
    if (count <= 5) return AppColors.heatmapLevel2;
    if (count <= 8) return AppColors.heatmapLevel3;
    return AppColors.heatmapLevel4;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final startDate = now.subtract(Duration(days: weeks * 7));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Month labels
        SizedBox(
          height: 16,
          child: Row(
            children: _buildMonthLabels(startDate, now),
          ),
        ),
        const SizedBox(height: 4),
        // Grid
        SizedBox(
          height: 7 * 14.0, // 7 days * cell size
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _buildWeekColumns(startDate, now),
          ),
        ),
        const SizedBox(height: 8),
        // Legend
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Text(
              'Less',
              style: TextStyle(
                color: AppColors.textTertiary,
                fontSize: 10,
              ),
            ),
            const SizedBox(width: 4),
            _buildLegendCell(AppColors.heatmapEmpty),
            _buildLegendCell(AppColors.heatmapLevel1),
            _buildLegendCell(AppColors.heatmapLevel2),
            _buildLegendCell(AppColors.heatmapLevel3),
            _buildLegendCell(AppColors.heatmapLevel4),
            const SizedBox(width: 4),
            const Text(
              'More',
              style: TextStyle(
                color: AppColors.textTertiary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendCell(Color color) {
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  List<Widget> _buildMonthLabels(DateTime start, DateTime end) {
    final labels = <Widget>[];
    DateTime current = start;
    int lastMonth = -1;

    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      if (current.month != lastMonth) {
        labels.add(
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              _monthShort(current.month),
              style: const TextStyle(
                color: AppColors.textTertiary,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
        lastMonth = current.month;
      }
      current = current.add(const Duration(days: 7));
    }

    return labels;
  }

  String _monthShort(int month) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[month];
  }

  List<Widget> _buildWeekColumns(DateTime start, DateTime end) {
    final columns = <Widget>[];

    // Adjust start to the beginning of the week (Sunday)
    DateTime weekStart =
        start.subtract(Duration(days: start.weekday % 7));

    while (weekStart.isBefore(end)) {
      final cells = <Widget>[];
      for (int day = 0; day < 7; day++) {
        final date = weekStart.add(Duration(days: day));
        final dateKey = DateTime(date.year, date.month, date.day);
        final count = contributions[dateKey] ?? 0;

        cells.add(
          Tooltip(
            message: '${date.month}/${date.day}: $count contributions',
            child: Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                color: date.isAfter(end)
                    ? Colors.transparent
                    : _getColor(count),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }

      columns.add(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: cells,
        ),
      );

      weekStart = weekStart.add(const Duration(days: 7));
    }

    return columns;
  }
}

/// Creates demo contribution data for testing
Map<DateTime, int> generateDemoContributions() {
  final now = DateTime.now();
  final contributions = <DateTime, int>{};

  for (int i = 0; i < 140; i++) {
    final date = now.subtract(Duration(days: i));
    final dateKey = DateTime(date.year, date.month, date.day);
    // Simulate realistic contribution pattern
    final dayOfWeek = date.weekday;
    int count;
    if (dayOfWeek == DateTime.saturday || dayOfWeek == DateTime.sunday) {
      count = (i % 5 == 0) ? (i % 3) + 1 : 0;
    } else {
      count = (i % 3 == 0) ? 0 : (i % 7) + 1;
    }
    contributions[dateKey] = count;
  }

  return contributions;
}
// codelingo-135
