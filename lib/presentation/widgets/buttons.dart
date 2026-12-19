import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum ButtonTone { primary, secondary, inverse }

/// The app's one button. Primary for the main action on a screen,
/// secondary for alternatives, inverse for "Continue with GitHub".
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.tone = ButtonTone.primary,
    this.expand = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final bool isLoading;
  final ButtonTone tone;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = switch (tone) {
      ButtonTone.primary => (c.accent, c.onAccent),
      ButtonTone.secondary => (c.raised, c.text),
      ButtonTone.inverse => (c.text, c.background),
    };

    final Widget child;
    if (isLoading) {
      child = SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: foreground),
      );
    } else {
      final lead = leading ?? (icon != null ? Icon(icon, size: 20) : null);
      child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 8)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );
    }

    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: isLoading ? background : c.raised,
        disabledForegroundColor: isLoading ? foreground : c.textMuted,
        minimumSize: Size(expand ? double.infinity : 0, compact ? 44 : 52),
        padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
        textStyle: TextStyle(
          fontFamily: AppType.family,
          fontSize: compact ? 15 : 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: child,
    );
  }
}
