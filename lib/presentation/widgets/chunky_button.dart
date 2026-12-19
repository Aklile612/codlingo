import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// The app's main action button: a solid face sitting on a darker edge that
/// it sinks into when pressed, like a key on a keyboard.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.xp,
    this.foreground = AppColors.ink,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.expand = true,
    this.height = 54,
  });

  /// A quieter button for second choices.
  const ChunkyButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.expand = true,
    this.height = 50,
  }) : color = AppColors.surfaceRaised,
       foreground = AppColors.textPrimary;

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color foreground;
  final IconData? icon;
  final Widget? leading;
  final bool isLoading;
  final bool expand;
  final double height;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  static const double _depth = 4;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _activate() {
    HapticFeedback.lightImpact();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final showActive = _enabled || widget.isLoading;
    final face = showActive ? widget.color : AppColors.surfaceRaised;
    final edge = showActive ? AppColors.deepen(widget.color) : AppColors.line;
    final foreground = showActive ? widget.foreground : AppColors.textMuted;
    final sink = _pressed ? _depth : 0.0;

    final Widget content;
    if (widget.isLoading) {
      content = SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.6, color: foreground),
      );
    } else {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            const SizedBox(width: 10),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, size: 20, color: foreground),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.button.copyWith(color: foreground),
            ),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      onTap: _enabled ? _activate : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? _activate : null,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 70),
          padding: EdgeInsets.only(top: sink, bottom: _depth - sink),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 70),
            height: widget.height,
            width: widget.expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: widget.expand ? Alignment.center : null,
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: edge, offset: Offset(0, _depth - sink))],
            ),
            child: widget.expand ? content : Center(widthFactor: 1, child: content),
          ),
        ),
      ),
    );
  }
}
