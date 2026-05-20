import 'dart:ui';

class AppColors {
  AppColors._();

  // Primary Brand Colors (Neon Cyberpunk)
  static const Color primary = Color(0xFF00FF9F);       // Electric Neon Green
  static const Color primaryDark = Color(0xFF00B36F);
  static const Color primaryLight = Color(0xFF4DFFB9);

  // Accent Colors
  static const Color xpBlue = Color(0xFF22F0FF);        // Subtle Cyan
  static const Color xpBlueDark = Color(0xFF1899D6);
  static const Color streakOrange = Color(0xFFFF9600);   // Streak flame
  static const Color streakOrangeLight = Color(0xFFFFBF00);
  static const Color heartRed = Color(0xFFFF4B4B);       // Hearts / lives
  static const Color heartRedDark = Color(0xFFEA2B2B);
  static const Color gold = Color(0xFFFFD700);           // Achievement gold
  static const Color purple = Color(0xFFC026FF);         // Intense Purple

  // Background Colors (Deep Cyberpunk Dark Theme)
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
  static const Color success = Color(0xFF00FF9F);
  static const Color warning = Color(0xFFFF9600);
  static const Color error = Color(0xFFFF4B4B);
  static const Color info = Color(0xFF22F0FF);

  // Gradient Presets
  static const List<Color> primaryGradient = [
    Color(0xFF00FF9F),
    Color(0xFF00D16A),
  ];

  static const List<Color> xpGradient = [
    Color(0xFF1CB0F6),
    Color(0xFF1899D6),
  ];

  static const List<Color> streakGradient = [
    Color(0xFFFFBF00),
    Color(0xFFFF9600),
    Color(0xFFFF6B00),
  ];

  static const List<Color> heartGradient = [
    Color(0xFFFF6B6B),
    Color(0xFFFF4B4B),
    Color(0xFFEA2B2B),
  ];

  static const List<Color> backgroundGradient = [
    Color(0xFF050505),
    Color(0xFF0F0F0F),
    Color(0xFF020202),
  ];

  // League Colors
  static const Color leagueBronze = Color(0xFFCD7F32);
  static const Color leagueSilver = Color(0xFFC0C0C0);
  static const Color leagueGold = Color(0xFFFFD700);
  static const Color leagueDiamond = Color(0xFF00D4FF);

  // Contribution Heatmap
  static const Color heatmapEmpty = Color(0xFF0F0F0F);
  static const Color heatmapLevel1 = Color(0xFF004D30);
  static const Color heatmapLevel2 = Color(0xFF008050);
  static const Color heatmapLevel3 = Color(0xFF00D182);
  static const Color heatmapLevel4 = Color(0xFF00FF9F);
}
