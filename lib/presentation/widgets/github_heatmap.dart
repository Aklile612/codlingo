import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';

class GithubHeatmap extends StatelessWidget {
  final int totalContributions;
  final List<DateTime> contributionDates;
  final Map<String, int> contributionCounts;
  
  const GithubHeatmap({
    super.key,
    required this.totalContributions,
    this.contributionDates = const [],
    this.contributionCounts = const {},
  });

  Color _getColorForIntensity(double intensity) {
    if (intensity == 0.0) return AppColors.heatmapEmpty;
    if (intensity <= 0.25) return AppColors.heatmapLevel1;
    if (intensity <= 0.5) return AppColors.heatmapLevel2;
    if (intensity <= 0.75) return AppColors.heatmapLevel3;
    return AppColors.heatmapLevel4;
  }

  @override
  Widget build(BuildContext context) {
    const int days = 7;
    final Map<String, int> dateCounts = contributionCounts.isNotEmpty
        ? contributionCounts
        : <String, int>{
            for (final d in contributionDates)
              "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}": 1,
          };

    final today = DateTime.now(); 
    final todayString = "${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}";
    DateTime startDate = DateTime(today.year, 1, 1);
    
    startDate = startDate.subtract(Duration(days: startDate.weekday % 7));
    
    final int daysDiff = today.difference(startDate).inDays;
    final int weeks = (daysDiff / 7).ceil() + 1;

    List<List<double>> chartData = List.generate(
      weeks,
      (col) => List.generate(
        days,
        (row) {
          final currentDay = startDate.add(Duration(days: col * 7 + row));
          final dateString = "${currentDay.year}-${currentDay.month.toString().padLeft(2, '0')}-${currentDay.day.toString().padLeft(2, '0')}";
          
          if (currentDay.isAfter(today) && dateString != todayString) return 0.0;
          
          final count = dateCounts[dateString] ?? 0;
          if (count == 0) return 0.0;
          if (count <= 2) return 0.25;
          if (count <= 5) return 0.5;
          if (count <= 10) return 0.75;
          return 1.0;
        },
      ),
    );
    final List<String> allMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final List<String> monthLabels = allMonths.sublist(0, today.month);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Contributions',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      '$totalContributions Total',
                      style: GoogleFonts.firaCode(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        shadows: [
                          Shadow(
                            color: AppColors.primary.withValues(alpha: 0.6),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                
                SizedBox(
                  height: 165, 
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: false, 
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const SizedBox(width: 32), 
                            ...List.generate(monthLabels.length, (index) {
                              return Container(
                                width: 18.0 * 4.33, 
                                padding: const EdgeInsets.only(left: 4),
                                child: Text(
                                  monthLabels[index],
                                  style: GoogleFonts.firaCode(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 8),
                        
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 12, top: 2),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _buildDayLabel('Mon'),
                                  const SizedBox(height: 4),
                                  _buildDayLabel(''),
                                  const SizedBox(height: 4),
                                  _buildDayLabel('Wed'),
                                  const SizedBox(height: 4),
                                  _buildDayLabel(''),
                                  const SizedBox(height: 4),
                                  _buildDayLabel('Fri'),
                                  const SizedBox(height: 4),
                                  _buildDayLabel(''),
                                  const SizedBox(height: 4),
                                  _buildDayLabel('Sun'),
                                ],
                              ),
                            ),
                            
                            ...List.generate(weeks, (colIndex) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2.0),
                                child: Column(
                                  children: List.generate(days, (rowIndex) {
                                    final currentDay = startDate.add(Duration(days: colIndex * 7 + rowIndex));
                                    final dateString = "${currentDay.year}-${currentDay.month.toString().padLeft(2, '0')}-${currentDay.day.toString().padLeft(2, '0')}";
                                    final isToday = dateString == todayString;
                                    
                                    final intensity = chartData[colIndex][rowIndex];
                                    final bool hasActivity = intensity > 0.0;
                                    
                                    Widget square = Container(
                                      width: 14,
                                      height: 14,
                                      margin: const EdgeInsets.only(bottom: 4),
                                      decoration: BoxDecoration(
                                        color: _getColorForIntensity(intensity),
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                          color: hasActivity 
                                              ? AppColors.primary.withValues(alpha: 0.3) 
                                              : (isToday ? AppColors.primary.withValues(alpha: 0.8) : Colors.transparent),
                                          width: isToday && !hasActivity ? 1.5 : 0.5,
                                        ),
                                        boxShadow: hasActivity
                                            ? [
                                                BoxShadow(
                                                  color: _getColorForIntensity(intensity).withValues(alpha: 0.7),
                                                  blurRadius: intensity > 0.5 ? 8 : 4,
                                                  spreadRadius: intensity > 0.5 ? 2 : 0,
                                                )
                                              ]
                                            : null,
                                      ),
                                    );

                                    // Add blinking effect for today
                                    return isToday ? _BlinkingTodaySquare(child: square) : square;
                                  }),
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                    
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Less',
                      style: GoogleFonts.firaCode(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildLegendBox(AppColors.heatmapEmpty),
                    const SizedBox(width: 4),
                    _buildLegendBox(AppColors.heatmapLevel1),
                    const SizedBox(width: 4),
                    _buildLegendBox(AppColors.heatmapLevel2),
                    const SizedBox(width: 4),
                    _buildLegendBox(AppColors.heatmapLevel3),
                    const SizedBox(width: 4),
                    _buildLegendBox(AppColors.heatmapLevel4),
                    const SizedBox(width: 8),
                    Text(
                      'More',
                      style: GoogleFonts.firaCode(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayLabel(String label) {
    return SizedBox(
      height: 14,
      child: Text(
        label,
        style: GoogleFonts.firaCode(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  Widget _buildLegendBox(Color color) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _BlinkingTodaySquare extends StatefulWidget {
  final Widget child;

  const _BlinkingTodaySquare({required this.child});

  @override
  _BlinkingTodaySquareState createState() => _BlinkingTodaySquareState();
}

class _BlinkingTodaySquareState extends State<_BlinkingTodaySquare>
  with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: widget.child,
    );
  }
}

// codelingo-151
