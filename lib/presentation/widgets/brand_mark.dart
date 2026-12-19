import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'octicons.dart';

/// The app icon: a flame on a rounded square.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Codlingo',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(size * 0.3)),
        alignment: Alignment.center,
        child: Octicon(Octicons.flame, size: size * 0.52, color: c.onAccent),
      ),
    );
  }
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.fontSize = 22});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Codlingo',
      style: context.type.title.copyWith(fontSize: fontSize, letterSpacing: -0.4),
    );
  }
}
