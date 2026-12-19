import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import 'octicons.dart';

/// The app icon: a flame on a chunky orange key.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    final depth = size * 0.07;
    return Semantics(
      label: 'Codlingo',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        margin: EdgeInsets.only(bottom: depth),
        decoration: BoxDecoration(
          color: AppColors.flame,
          borderRadius: BorderRadius.circular(size * 0.28),
          boxShadow: [
            BoxShadow(color: AppColors.deepen(AppColors.flame), offset: Offset(0, depth)),
          ],
        ),
        alignment: Alignment.center,
        child: Octicon(Octicons.flame, size: size * 0.56, color: AppColors.ink),
      ),
    );
  }
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.fontSize = 28});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'codlingo',
      style: GoogleFonts.rubik(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: AppColors.textPrimary,
      ),
    );
  }
}
