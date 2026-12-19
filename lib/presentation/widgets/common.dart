import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

// ── Formatting ─────────────────────────────────────────────

String formatCount(int value) => NumberFormat.decimalPattern().format(value);

String formatCompact(int value) =>
    value < 1000 ? '$value' : NumberFormat.compact().format(value).toLowerCase();

/// "3d 4h", "5h 12m", "12m", "under a minute".
String formatTimeLeft(Duration left) {
  if (left.isNegative || left.inSeconds < 60) return 'under a minute';
  final days = left.inDays;
  final hours = left.inHours % 24;
  final minutes = left.inMinutes % 60;
  if (days > 0) return hours > 0 ? '${days}d ${hours}h' : '${days}d';
  if (left.inHours > 0) return minutes > 0 ? '${left.inHours}h ${minutes}m' : '${left.inHours}h';
  return '${minutes}m';
}

String formatAgo(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return DateFormat.MMMd().format(time);
}

DateTime nextLocalMidnight([DateTime? now]) {
  final t = now ?? DateTime.now();
  return DateTime(t.year, t.month, t.day + 1);
}

/// Monday 00:00 local, when weekly quests reset.
DateTime nextLocalMonday([DateTime? now]) {
  final t = now ?? DateTime.now();
  return DateTime(t.year, t.month, t.day + (8 - t.weekday));
}

// ── Links ──────────────────────────────────────────────────

Future<void> openExternal(Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) AppGlobals.showMessage("Couldn't open ${uri.host}.");
  } catch (_) {
    AppGlobals.showMessage("Couldn't open ${uri.host}.");
  }
}

// ── Building blocks ───────────────────────────────────────

/// Round avatar that falls back to an initial when there's no picture.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.url,
    required this.name,
    this.size = 40,
    this.ringColor,
    this.square = false,
  });

  final String url;
  final String name;
  final double size;
  final Color? ringColor;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fallback = Container(
      color: AppColors.surfaceRaised,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: AppText.heading.copyWith(fontSize: size * 0.42, color: AppColors.textSecondary),
      ),
    );
    final image =
        url.isEmpty
            ? fallback
            : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            );
    final radius = square ? BorderRadius.circular(size * 0.24) : BorderRadius.circular(size);

    return Container(
      width: size,
      height: size,
      padding: ringColor == null ? null : const EdgeInsets.all(2),
      decoration: BoxDecoration(borderRadius: radius, color: ringColor),
      child: ClipRRect(borderRadius: radius, child: image),
    );
  }
}

/// A raised surface for grouping content.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.surface,
    this.borderColor = AppColors.line,
    this.radius = 20,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor, width: 1.5),
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: AppText.title)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.caption),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A count with an icon, like the streak and XP counters at the top of Home.
class StatChip extends StatelessWidget {
  const StatChip({
    super.key,
    required this.icon,
    required this.value,
    required this.color,
    required this.semanticLabel,
    this.dimmed = false,
  });

  final Widget icon;
  final String value;
  final Color color;
  final String semanticLabel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Opacity(
        opacity: dimmed ? 0.55 : 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 5),
            Text(value, style: AppText.number.copyWith(color: color, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.color = AppColors.textSecondary, this.mono = false});

  final String label;
  final Color color;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final style = (mono ? AppText.mono : AppText.small).copyWith(color: color, fontSize: 12);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// A message about the state of the data, with an optional action.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.color = AppColors.review,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: AppText.caption.copyWith(color: AppColors.textPrimary)),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: color,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Rebuilds every [tick] with the time left until [target].
class Countdown extends StatefulWidget {
  const Countdown({
    super.key,
    required this.target,
    required this.builder,
    this.tick = const Duration(seconds: 30),
  });

  final DateTime target;
  final Widget Function(BuildContext context, Duration left) builder;
  final Duration tick;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.tick, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, widget.target.difference(DateTime.now()));
  }
}

/// Placeholder block shown while content loads.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
      alignment: Alignment.center,
      child: const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2.4),
      ),
    );
  }
}
