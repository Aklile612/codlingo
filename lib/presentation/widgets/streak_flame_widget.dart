import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class StreakFlameWidget extends StatefulWidget {
  final int streakCount;
  final double size;
  final bool showCount;

  const StreakFlameWidget({
    super.key,
    required this.streakCount,
    this.size = 64,
    this.showCount = true,
  });

  @override
  State<StreakFlameWidget> createState() => _StreakFlameWidgetState();
}

class _StreakFlameWidgetState extends State<StreakFlameWidget>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _glowController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: widget.streakCount > 0 ? 1.08 : 1.0,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 0.8,
    ).animate(CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.streakCount > 0;

    return AnimatedBuilder(
      animation: Listenable.merge([_pulseAnimation, _glowAnimation]),
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isActive
                      ? const RadialGradient(
                          colors: [
                            Color(0x40FF9600),
                            Color(0x00FF9600),
                          ],
                          radius: 1.5,
                        )
                      : null,
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: AppColors.streakOrange
                                .withValues(alpha: _glowAnimation.value * 0.5),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    isActive ? '🔥' : '❄️',
                    style: TextStyle(fontSize: widget.size * 0.6),
                  ),
                ),
              ),
              if (widget.showCount) ...[
                const SizedBox(height: 4),
                Text(
                  '${widget.streakCount}',
                  style: TextStyle(
                    fontSize: widget.size * 0.35,
                    fontWeight: FontWeight.w800,
                    color: isActive
                        ? AppColors.streakOrange
                        : AppColors.textTertiary,
                  ),
                ),
                Text(
                  widget.streakCount == 1 ? 'day streak' : 'day streak',
                  style: TextStyle(
                    fontSize: widget.size * 0.18,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
// codelingo-103
// codelingo-143
