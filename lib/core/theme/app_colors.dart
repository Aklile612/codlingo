import 'dart:ui';

class AppColors {
  AppColors._();

  // Primary Brand Colors (Neon Cyberpunk)
  static const Color primary = Color(0xFF00FF9F);       // Electric Neon Green
  static const Color primaryDark = Color(0xFF00B36F);
  static const Color primaryLight = Color(0xFF4DFFB9);

  // Accent Colors
  static const Color xpBlue = primary;
  static const Color xpBlueDark = primaryDark;
  static const Color streakOrange = primary;
  static const Color streakOrangeLight = primaryLight;
  static const Color heartRed = primary;
  static const Color heartRedDark = primaryDark;
  static const Color gold = primary;
  static const Color purple = primary;

  
  static const Color backgroundDark = Color(0xFF050505);
  static const Color backgroundCard = Color(0xFF0F0F0F);
  static const Color backgroundCardLight = Color(0xFF151515);
  static const Color backgroundElevated = Color(0xFF1C1C1C);
  static const Color surfaceDark = Color(0xFF080808);

  // Text Colors
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFAFBFC9);
  static const Color textTertiary = Color(0xFF6B8A99);
  static const Color textMuted = Color(0xFF4A6572);

  // Status Colors
  static const Color success = primary;
  static const Color warning = primary;
  static const Color error = primary;
  static const Color info = primary;

  // Gradient Presets
  static const List<Color> primaryGradient = [
    primary,
    primaryDark,
  ];

  static const List<Color> xpGradient = primaryGradient;
  static const List<Color> streakGradient = primaryGradient;
  static const List<Color> heartGradient = primaryGradient;

  static const List<Color> backgroundGradient = [
    Color(0xFF050505),
    Color(0xFF0F0F0F),
    Color(0xFF020202),
  ];

  // League Colors
  static const Color leagueBronze = Color(0xFF004D30); // Very dim green
  static const Color leagueSilver = Color(0xFF008050); // Mid green
  static const Color leagueGold = primaryDark;
  static const Color leagueDiamond = primary;

  // Contribution Heatmap
  static const Color heatmapEmpty = Color(0xFF0F0F0F);
  static const Color heatmapLevel1 = Color(0xFF004D30);
  static const Color heatmapLevel2 = Color(0xFF008050);
  static const Color heatmapLevel3 = Color(0xFF00D182);
  static const Color heatmapLevel4 = Color(0xFF00FF9F);
}
// codelingo-113
