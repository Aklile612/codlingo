import 'package:flutter/painting.dart';

/// Codlingo's palette.
///
/// The base is a deep ink-navy, the color of an editor at night. Every accent
/// means exactly one thing, so a color on screen tells you what it is about:
/// orange is your streak, gold is XP (and the main action), coral is hearts,
/// and each quest kind borrows the color GitHub uses for it.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color ink = Color(0xFF131A2E);
  static const Color surface = Color(0xFF1B2440);
  static const Color surfaceRaised = Color(0xFF243052);
  static const Color line = Color(0xFF2D3A61);

  // Text
  static const Color textPrimary = Color(0xFFF4F1E8);
  static const Color textSecondary = Color(0xFFA9B1CF);
  static const Color textMuted = Color(0xFF6F7AA3);

  // Meaning
  static const Color flame = Color(0xFFFF7A1A);
  static const Color xp = Color(0xFFFFC83D);
  static const Color heart = Color(0xFFFF4F6D);

  // Quest kinds
  static const Color commit = Color(0xFF34D399);
  static const Color pullRequest = Color(0xFFA48BFF);
  static const Color review = Color(0xFF4CC3FF);
  static const Color issue = Color(0xFFF472B6);

  // Leagues
  static const Color bronze = Color(0xFFD08A57);
  static const Color silver = Color(0xFFC3CBE0);
  static const Color gold = Color(0xFFFFC83D);
  static const Color diamond = Color(0xFF7DE3FF);

  // Contribution graph: GitHub's own dark-theme greens, so it reads as
  // "your GitHub graph" at a glance.
  static const Color heat0 = Color(0xFF222C4B);
  static const Color heat1 = Color(0xFF0E4429);
  static const Color heat2 = Color(0xFF006D32);
  static const Color heat3 = Color(0xFF26A641);
  static const Color heat4 = Color(0xFF39D353);

  static const List<Color> heatScale = [heat0, heat1, heat2, heat3, heat4];

  /// The darker "edge" under a chunky button or tile of [color].
  static Color deepen(Color color, [double amount = 0.34]) {
    return Color.lerp(color, const Color(0xFF000000), amount)!;
  }

  static Color forLeague(String tier) {
    switch (tier.toLowerCase()) {
      case 'diamond':
        return diamond;
      case 'gold':
        return gold;
      case 'silver':
        return silver;
      default:
        return bronze;
    }
  }
}
