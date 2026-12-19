import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_globals.dart';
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

/// Round avatar that falls back to initials when there's no picture.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.url, required this.name, this.size = 40});

  final String url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final words = name.trim().split(RegExp(r'[\s_-]+')).where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty ? '?' : words.take(2).map((w) => w[0].toUpperCase()).join();
    final fallback = Container(
      color: c.raised,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: context.type.heading.copyWith(fontSize: size * 0.36, color: c.text),
      ),
    );
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child:
            url.isEmpty
                ? fallback
                : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// A rounded surface with a hairline border.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Rows in one card, separated by hairlines.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children, this.dividerIndent = 16});

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: dividerIndent, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 12),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: context.type.title))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A screen title with an optional line under it.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.subtitle, this.trailing});

  final String title;
  final Widget? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 0, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: context.type.display)),
                if (subtitle != null) ...[const SizedBox(height: 4), subtitle!],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A small label, such as an issue's labels or language.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.mono = false, this.color});

  final String label;
  final bool mono;

  /// Tints the tag, for labels like "good first issue".
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = color;
    final style = mono ? context.type.mono.copyWith(fontSize: 12) : context.type.label;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint == null ? c.raised : tint.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: style.copyWith(color: tint ?? c.textSecondary, fontSize: mono ? 12 : 13),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// A quiet message about the state of things, with an optional action.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = isError ? c.danger : c.textMuted;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: isError ? c.danger.withValues(alpha: 0.1) : c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isError ? c.danger.withValues(alpha: 0.3) : c.line),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: tint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.type.body.copyWith(fontSize: 14, height: 1.35, color: c.text),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(actionLabel!),
            )
          else
            const SizedBox(width: 6),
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

class LoadingCard extends StatelessWidget {
  const LoadingCard({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: SizedBox(
        height: height - 32,
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      ),
    );
  }
}
