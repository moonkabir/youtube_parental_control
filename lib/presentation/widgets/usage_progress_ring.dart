import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';

class UsageProgressRing extends StatelessWidget {
  final int usedSeconds;
  final int limitSeconds;
  final bool isLimitEnabled;
  final double size;

  const UsageProgressRing({
    super.key,
    required this.usedSeconds,
    required this.limitSeconds,
    required this.isLimitEnabled,
    this.size = 188,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fraction = (!isLimitEnabled || limitSeconds <= 0)
        ? 0.0
        : (usedSeconds / limitSeconds).clamp(0.0, 1.0);
    final percentage = (!isLimitEnabled || limitSeconds <= 0)
        ? 0
        : ((usedSeconds / limitSeconds) * 100).floor().clamp(0, 100);

    final activeColor = !isLimitEnabled
        ? colors.secondary
        : fraction >= 1.0
            ? colors.error
            : fraction >= 0.8
                ? colors.tertiary
                : colors.primary;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: const Duration(milliseconds: 600),
            builder: (context, animatedValue, _) {
              return CustomPaint(
                size: Size.square(size),
                painter: _RingPainter(
                  fraction: isLimitEnabled ? animatedValue : 0,
                  trackColor: colors.surfaceContainerHighest,
                  progressColor: activeColor,
                  strokeWidth: 16,
                ),
              );
            },
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                TimeFormatter.formatDuration(usedSeconds),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                isLimitEnabled
                    ? 'of ${TimeFormatter.formatDuration(limitSeconds)}'
                    : 'No daily limit',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
              if (isLimitEnabled) ...[
                const SizedBox(height: 4),
                Text(
                  '$percentage% used',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: activeColor,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  const _RingPainter({
    required this.fraction,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (fraction > 0) {
      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * fraction,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.trackColor != trackColor;
  }
}
