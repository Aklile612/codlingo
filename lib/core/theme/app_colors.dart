import 'package:flutter/material.dart';

/// Codlingo's colours. The app is dark: near-black backgrounds, one orange
/// accent for the streak, and GitHub's own colours for commits, pull
/// requests, reviews and issues so they read the way they do on github.com.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.xp,
    required this.success,
    required this.danger,
    required this.commit,
    required this.pullRequest,
    required this.review,
    required this.issue,
    required this.heat,
  });

  final Color background;
  final Color surface;

  /// Chips, tracks and secondary buttons, one step above [surface].
  final Color raised;
  final Color line;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color xp;
  final Color success;
  final Color danger;

  final Color commit;
  final Color pullRequest;
  final Color review;
  final Color issue;

  /// Contribution graph, from no contributions to the busiest days.
  final List<Color> heat;

  static const night = AppPalette(
    background: Color(0xFF0C0D11),
    surface: Color(0xFF16181E),
    raised: Color(0xFF23262E),
    line: Color(0xFF242730),
    text: Color(0xFFF3F4F6),
    textSecondary: Color(0xFFB3B8C3),
    textMuted: Color(0xFF8D92A0),
    accent: Color(0xFFFF7A30),
    onAccent: Color(0xFF1A0E07),
    xp: Color(0xFFFFC145),
    success: Color(0xFF3FB950),
    danger: Color(0xFFFF6B6B),
    commit: Color(0xFF3FB950),
    pullRequest: Color(0xFFA371F7),
    review: Color(0xFF58A6FF),
    issue: Color(0xFFF0883E),
    heat: [
      Color(0xFF1D2027),
      Color(0xFF4A2414),
      Color(0xFF8A3A16),
      Color(0xFFD45A1E),
      Color(0xFFFF8A45),
    ],
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) => t < 0.5 || other == null ? this : other;
}
