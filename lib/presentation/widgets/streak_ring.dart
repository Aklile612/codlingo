import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'common.dart';
import 'octicons.dart';

/// The streak, inside a ring that empties as midnight gets closer.
///
/// Once you've shipped today the ring is full: the streak is safe.
class StreakRing extends StatelessWidget {
  const StreakRing({super.key, required this.streak, required this.activeToday, this.size = 236});

  final int streak;
  final bool activeToday;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Countdown(
      target: nextLocalMidnight(),
      tick: const Duration(minutes: 1),
      builder: (context, left) {
        final value = activeToday ? 1.0 : (left.inSeconds / Duration.secondsPerDay).clamp(0.0, 1.0);
        final status = activeToday ? 'shipped today' : '${formatTimeLeft(left)} left today';
        return Semantics(
          label: '$streak day streak, $status',
          excludeSemantics: true,
          child: RingDial(
            value: value,
            size: size,
            lit: streak > 0 || activeToday,
            number: '$streak',
            label: 'day streak',
          ),
        );
      },
    );
  }
}

/// A ring with a flame, a big number and a label. Animates to [value].
class RingDial extends StatelessWidget {
  const RingDial({
    super.key,
    required this.value,
    required this.number,
    required this.label,
    this.lit = true,
    this.size = 236,
    this.stroke = 14,
  });

  final double value;
  final String number;
  final String label;
  final bool lit;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final still = MediaQuery.of(context).disableAnimations;
    final scale = size / 236;

    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? value : 0, end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder:
            (context, v, child) => CustomPaint(
              painter: _RingPainter(value: v, track: c.line, color: c.accent, stroke: stroke),
              child: child,
            ),
        child: Padding(
          padding: EdgeInsets.all(stroke + 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Octicon(Octicons.flame, size: 30 * scale, color: lit ? c.accent : c.textMuted),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(number, style: type.hero.copyWith(fontSize: 84 * scale)),
              ),
              Text(label, style: type.caption.copyWith(fontSize: 15 * scale)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.track,
    required this.color,
    required this.stroke,
  });

  final double value;
  final Color track;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
