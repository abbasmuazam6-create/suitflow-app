import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Bars standing on a tailor's measuring tape: the baseline carries ruler
/// ticks and the last bar (today) is drawn in full colour, the rest softer.
class TapeChart extends StatelessWidget {
  const TapeChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.tickColor,
    this.labelColor,
  });

  final List<int> values;
  final List<String> labels;
  final Color color;
  final Color? tickColor;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        SizedBox(
          height: AppSizes.chartHeight,
          width: double.infinity,
          child: CustomPaint(
            painter: _TapePainter(
              values: values,
              color: color,
              tick: tickColor ?? theme.colorScheme.outline,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: labelColor ?? theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _TapePainter extends CustomPainter {
  _TapePainter({required this.values, required this.color, required this.tick});

  final List<int> values;
  final Color color;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - AppSizes.tickHeight - AppSpacing.xs;
    final slot = values.isEmpty ? size.width : size.width / values.length;
    final barWidth = slot * 0.5;
    final peak = values.fold<int>(0, (m, v) => v > m ? v : m);

    for (var i = 0; i < values.length; i++) {
      final ratio = peak == 0 ? 0.0 : values[i] / peak;
      final height = (base * ratio).clamp(AppSizes.barMinHeight, base);
      final left = slot * i + (slot - barWidth) / 2;
      final paint = Paint()
        ..color = i == values.length - 1 ? color : color.withValues(alpha: 0.35);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, base - height, barWidth, height),
          topLeft: const Radius.circular(AppRadii.sm),
          topRight: const Radius.circular(AppRadii.sm),
        ),
        paint,
      );
    }

    final line = Paint()
      ..color = tick
      ..strokeWidth = 1;
    final y = base + AppSpacing.xs;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    for (var x = 0.0; x <= size.width; x += AppSizes.tickGap) {
      canvas.drawLine(Offset(x, y), Offset(x, y + AppSizes.tickHeight), line);
    }
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.values != values || old.color != color || old.tick != tick;
}
