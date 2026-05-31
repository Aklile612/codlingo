import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class HeartsIndicator extends StatefulWidget {
  final int currentHearts;
  final int maxHearts;

  const HeartsIndicator({
    super.key,
    required this.currentHearts,
    this.maxHearts = 5,
  });

  @override
  State<HeartsIndicator> createState() => _HeartsIndicatorState();
}

class _HeartsIndicatorState extends State<HeartsIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void didUpdateWidget(HeartsIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentHearts != widget.currentHearts) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.favorite,
          color: AppColors.heartRed,
          size: 20,
        ),
        const SizedBox(width: 4),
        Text(
          '${widget.currentHearts}',
          style: const TextStyle(
            color: AppColors.heartRed,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class HeartsRow extends StatelessWidget {
  final int currentHearts;
  final int maxHearts;
  final double heartSize;

  const HeartsRow({
    super.key,
    required this.currentHearts,
    this.maxHearts = 5,
    this.heartSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxHearts, (index) {
        final isFilled = index < currentHearts;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: AnimatedScale(
            scale: isFilled ? 1.0 : 0.85,
            duration: const Duration(milliseconds: 300),
            child: Icon(
              isFilled ? Icons.favorite : Icons.favorite_border,
              color: isFilled
                  ? AppColors.heartRed
                  : AppColors.textTertiary.withValues(alpha: 0.4),
              size: heartSize,
              shadows: isFilled
                  ? [
                      Shadow(
                        color: AppColors.heartRed.withValues(alpha: 0.4),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      }),
    );
  }
}
// codelingo-182
