import 'dart:ui';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';

class GithubHeatmap extends StatelessWidget {
  final int totalContributions;
  final List<DateTime> contributionDates;
  
  const GithubHeatmap({
    super.key,
    required this.totalContributions,
    this.contributionDates = const [],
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
    
    final Set<String> activeDates = contributionDates.map((d) {
       return "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
    }).toSet();

    // Clamp the timeline explicitly strictly to the current 2026 year constraint
    final today = DateTime.now(); 
    DateTime startDate = DateTime(today.year, 1, 1);
    
    // adjust to nearest Monday/Sunday fallback properly so columns align natively
    startDate = startDate.subtract(Duration(days: startDate.weekday % 7));
    
    // Dynamically calculate the active structural weeks span bounded within 2026
    final int daysDiff = today.difference(startDate).inDays;
    final int weeks = (daysDiff / 7).ceil() + 1;

    List<List<double>> chartData = List.generate(
      weeks,
      (col) => List.generate(
        days,
        (row) {
          final currentDay = startDate.add(Duration(days: col * 7 + row));
          final dateString = "${currentDay.year}-${currentDay.month.toString().padLeft(2, '0')}-${currentDay.day.toString().padLeft(2, '0')}";
          
          if (currentDay.isAfter(today)) return 0.0;
          
          // Provide fixed high intensity neon color for authentic contributions
          return activeDates.contains(dateString) ? 0.9 : 0.0;
        },
      ),
    );

    // Render month labels mapped explicitly only to the active 2026 boundary lengths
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
                
                // Heatmap container (horizontal scroll)
                SizedBox(
                  height: 165, // Height to accommodate labels + grid without overflow
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: false, 
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Month Header Row
                        Row(
                          children: [
                            const SizedBox(width: 32), // Match padding for day labels
                            ...List.generate(monthLabels.length, (index) {
                              return Container(
                                width: 18.0 * 4.33, // 18px per week * ~4.33 weeks per month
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
                        
                        // Days grid
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Day of week labels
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
                            
                            // Weeks columns
                            ...List.generate(weeks, (colIndex) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2.0),
                                child: Column(
                                  children: List.generate(days, (rowIndex) {
                                    final intensity = chartData[colIndex][rowIndex];
                                    final bool hasActivity = intensity > 0.0;
                                    
                                    // Deep diagnostic: if the array arrived empty, paint the 0,0 box red.
                                    Color blockColor = _getColorForIntensity(intensity);
                                    if (colIndex == 0 && rowIndex == 0 && contributionDates.isEmpty) {
                                      blockColor = Colors.red;
                                    }

                                    return Container(
                                      width: 14,
                                      height: 14,
                                      margin: const EdgeInsets.only(bottom: 4),
                                      decoration: BoxDecoration(
                                        color: blockColor,
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                          color: hasActivity 
                                              ? AppColors.primary.withValues(alpha: 0.3) 
                                              : Colors.transparent,
                                          width: 0.5,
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
                
                // Legend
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

