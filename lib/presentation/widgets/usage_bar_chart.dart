import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/domain/models/usage_models.dart';

class UsageBarChart extends StatefulWidget {
  final List<DailyUsageSummary> items;
  final int showEveryNthLabel;

  const UsageBarChart({
    super.key,
    required this.items,
    this.showEveryNthLabel = 1,
  });

  @override
  State<UsageBarChart> createState() => _UsageBarChartState();
}

class _UsageBarChartState extends State<UsageBarChart> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final selectedIdx =
        (_selectedIndex ?? widget.items.length - 1).clamp(0, widget.items.length - 1);
    final selected = widget.items[selectedIdx];
    final colors = Theme.of(context).colorScheme;

    var maxSec = 3600;
    for (final item in widget.items) {
      maxSec = math.max(maxSec, item.usedSeconds);
      if (item.isLimitEnabled) {
        maxSec = math.max(maxSec, item.limitSeconds);
      }
    }

    final overSelected =
        selected.isLimitEnabled && selected.usedSeconds >= selected.limitSeconds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${TimeFormatter.formatShortDate(selected.dateIso)} (${TimeFormatter.formatDayLabel(selected.dateIso)})',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              Text(
                TimeFormatter.formatDuration(selected.usedSeconds),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: overSelected ? colors.error : colors.primary,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  CustomPaint(
                    size: Size(constraints.maxWidth, 150),
                    painter: _BarChartPainter(
                      items: widget.items,
                      selectedIndex: selectedIdx,
                      maxSeconds: maxSec,
                      primaryColor: colors.primary,
                      errorColor: colors.error,
                      limitLineColor: colors.tertiary,
                    ),
                  ),
                  Row(
                    children: List.generate(widget.items.length, (i) {
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selectedIndex = i),
                          child: const SizedBox.expand(),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: List.generate(widget.items.length, (i) {
            final show =
                i % widget.showEveryNthLabel == 0 || i == widget.items.length - 1;
            final item = widget.items[i];
            return Expanded(
              child: Center(
                child: show
                    ? Text(
                        widget.showEveryNthLabel > 1
                            ? item.dateIso.substring(item.dateIso.length - 2)
                            : TimeFormatter.formatDayLabel(item.dateIso),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: i == selectedIdx
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              fontWeight: i == selectedIdx
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                      )
                    : const SizedBox.shrink(),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<DailyUsageSummary> items;
  final int selectedIndex;
  final int maxSeconds;
  final Color primaryColor;
  final Color errorColor;
  final Color limitLineColor;

  const _BarChartPainter({
    required this.items,
    required this.selectedIndex,
    required this.maxSeconds,
    required this.primaryColor,
    required this.errorColor,
    required this.limitLineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final slotWidth = size.width / items.length;
    final barWidth = math.max(4.0, slotWidth * 0.56);
    final selected = items[selectedIndex];

    if (selected.isLimitEnabled && selected.limitSeconds > 0) {
      final limitRatio = (selected.limitSeconds / maxSeconds).clamp(0.0, 1.0);
      final y = size.height * (1.0 - limitRatio);
      final dashPaint = Paint()
        ..color = limitLineColor.withValues(alpha: 0.8)
        ..strokeWidth = 2;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 8, size.width), y), dashPaint);
        x += 14;
      }
    }

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final ratio = (item.usedSeconds / maxSeconds).clamp(0.0, 1.0);
      final barHeight =
          math.max(size.height * ratio, item.usedSeconds > 0 ? 6.0 : 2.0);
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final top = size.height - barHeight;
      final overLimit = item.isLimitEnabled && item.usedSeconds >= item.limitSeconds;

      final color = overLimit
          ? (i == selectedIndex ? errorColor : errorColor.withValues(alpha: 0.6))
          : (i == selectedIndex ? primaryColor : primaryColor.withValues(alpha: 0.5));

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        Radius.circular(barWidth / 3),
      );
      canvas.drawRRect(rrect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.items != items ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.maxSeconds != maxSeconds;
  }
}
