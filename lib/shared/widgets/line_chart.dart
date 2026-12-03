import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A smooth line chart in the style of Swift Charts' `LineMark` with an `AreaMark`.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.values,
    required this.color,
    this.centered = false,
    this.filled = true,
    this.height = 110,
    this.gridColor,
    this.strokeWidth = 2.2,
  });

  final List<double> values;
  final Color color;

  /// Centre the axis on zero (for lean, where left is negative and right positive).
  final bool centered;
  final bool filled;
  final double height;

  /// Grid line colour; the separator colour when null.
  final Color? gridColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineChartPainter(
          values: values,
          color: context.resolve(color),
          grid: context.resolve(gridColor ?? AppColors.separator),
          zero: context.resolve(gridColor ?? AppColors.tertiaryLabel),
          centered: centered,
          filled: filled,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.values,
    required this.color,
    required this.grid,
    required this.zero,
    required this.centered,
    required this.filled,
    required this.strokeWidth,
  });

  final List<double> values;
  final Color color, grid, zero;
  final bool centered, filled;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 0.5;
    for (final y in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (centered) {
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        Paint()
          ..color = zero
          ..strokeWidth = 1,
      );
    }
    if (values.length < 2) return;

    final double lo, hi;
    if (centered) {
      final extent = values.map((v) => v.abs()).reduce(math.max).clamp(1.0, double.infinity);
      lo = -extent * 1.1;
      hi = extent * 1.1;
    } else {
      lo = 0;
      hi = values.reduce(math.max).clamp(1.0, double.infinity) * 1.1;
    }
    Offset point(int i) =>
        Offset(i / (values.length - 1) * size.width, size.height - (values[i] - lo) / (hi - lo) * size.height);

    // Smooth through the midpoints, so the line has no corners.
    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = point(i - 1), b = point(i);
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      line.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
    }
    final last = point(values.length - 1);
    line.lineTo(last.dx, last.dy);

    if (filled && !centered) {
      final area = Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.16));
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LineChartPainter old) => old.values != values || old.color != color;
}
