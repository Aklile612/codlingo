import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Type scale. Rubik carries everything; its softened corners give the game
/// feel without going childish. JetBrains Mono is reserved for things that
/// are literally code: repo slugs, issue numbers, the "Fixes #123" line.
class AppText {
  AppText._();

  static TextStyle get display => GoogleFonts.rubik(
    fontSize: 34,
    height: 1.08,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    color: AppColors.textPrimary,
  );

  static TextStyle get title => GoogleFonts.rubik(
    fontSize: 22,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.textPrimary,
  );

  static TextStyle get heading => GoogleFonts.rubik(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get body => GoogleFonts.rubik(
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static TextStyle get bodyStrong => GoogleFonts.rubik(
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get caption => GoogleFonts.rubik(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static TextStyle get small => GoogleFonts.rubik(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );

  static TextStyle get number =>
      GoogleFonts.rubik(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary);

  static TextStyle get button =>
      GoogleFonts.rubik(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.1);

  static TextStyle get mono => GoogleFonts.jetBrainsMono(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);
    final textTheme = GoogleFonts.rubikTextTheme(
      base.textTheme,
    ).apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.ink,
      canvasColor: AppColors.ink,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.xp,
        onPrimary: AppColors.ink,
        secondary: AppColors.flame,
        onSecondary: AppColors.ink,
        tertiary: AppColors.pullRequest,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.heart,
        onError: AppColors.ink,
      ),
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        scrolledUnderElevation: 0,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          textStyle: GoogleFonts.rubik(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceRaised,
        contentTextStyle: GoogleFonts.rubik(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.xp),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.line,
      ),
    );
  }
}
