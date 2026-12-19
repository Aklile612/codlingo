import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type scale. Figtree for everything; JetBrains Mono only for things that
/// are literally code, like repo names and the "Fixes #123" line.
class AppType {
  const AppType(this._c);

  final AppPalette _c;

  static const family = 'Figtree';
  static const monoFamily = 'JetBrains Mono';
  static const _tabular = [FontFeature.tabularFigures()];

  /// The streak number in the ring.
  TextStyle get hero => TextStyle(
    fontFamily: family,
    fontSize: 84,
    height: 1.0,
    fontWeight: FontWeight.w900,
    letterSpacing: -3,
    fontFeatures: _tabular,
    color: _c.text,
  );

  TextStyle get display => TextStyle(
    fontFamily: family,
    fontSize: 30,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: _c.text,
  );

  TextStyle get title => TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    color: _c.text,
  );

  TextStyle get heading => TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: _c.text,
  );

  TextStyle get body => TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: _c.textSecondary,
  );

  TextStyle get bodyStrong => TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: _c.text,
  );

  TextStyle get caption => TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: _c.textMuted,
  );

  TextStyle get label => TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: _c.textMuted,
  );

  TextStyle get number => TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabular,
    color: _c.text,
  );

  TextStyle get mono => TextStyle(
    fontFamily: monoFamily,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: _c.textMuted,
  );
}

extension ThemeContext on BuildContext {
  AppPalette get colors => Theme.of(this).extension<AppPalette>() ?? AppPalette.night;
  AppType get type => AppType(colors);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark => _build(AppPalette.night);

  static ThemeData _build(AppPalette c) {
    final type = AppType(c);
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      error: c.danger,
      onError: c.background,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.textSecondary,
      outline: c.line,
      outlineVariant: c.line,
      surfaceContainerHighest: c.raised,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: AppType.family,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      extensions: [c],
      textTheme: TextTheme(
        bodyLarge: type.body,
        bodyMedium: type.body,
        bodySmall: type.caption,
        titleLarge: type.title,
        titleMedium: type.heading,
        labelLarge: type.bodyStrong,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: c.background,
        foregroundColor: c.text,
        centerTitle: false,
        titleTextStyle: type.title,
      ),
      iconTheme: IconThemeData(color: c.textSecondary, size: 22),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.raised,
          disabledForegroundColor: c.textMuted,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(
            fontFamily: AppType.family,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          textStyle: const TextStyle(
            fontFamily: AppType.family,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected) ? c.accent : c.textMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => type.label.copyWith(
            color: states.contains(WidgetState.selected) ? c.accent : c.textMuted,
          ),
        ),
      ),
      badgeTheme: BadgeThemeData(backgroundColor: c.accent, smallSize: 8),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.onAccent : c.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.accent : c.raised,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.raised,
        contentTextStyle: type.body.copyWith(color: c.text, fontSize: 14),
        actionTextColor: c.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.raised,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: type.title,
        contentTextStyle: type.body,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: c.surface,
        dialHandColor: c.accent,
        dialBackgroundColor: c.raised,
        hourMinuteColor: c.raised,
        hourMinuteTextColor: c.text,
        dayPeriodColor: c.accent.withValues(alpha: 0.2),
        dayPeriodTextColor: c.text,
        entryModeIconColor: c.textMuted,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
