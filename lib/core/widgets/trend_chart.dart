import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A running value between 0 and 1, drawn as a soft line.
class TrendChart extends StatelessWidget {
  const TrendChart(
    this.values, {
    super.key,
    this.height = 112,
    this.grid = true,
    required this.label,
  });

  final List<double> values;
  final double height;
  final bool grid;

  /// What the line says, for screen readers.
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _Trend(
          values,
          context.colors.primary,
          context.colors.accent,
          grid ? context.colors.border : null,
        ),
      ),
    ),
  );
}

class _Trend extends CustomPainter {
  const _Trend(this.values, this.from, this.to, this.grid);

  final List<double> values;
  final Color from;
  final Color to;
  final Color? grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (grid case final color?) {
      for (var i = 0; i < 4; i++) {
        final y = size.height * i / 4;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()..color = color,
        );
      }
    }
    if (values.length < 2) return;
    const pad = 6.0;
    Offset at(int i) => Offset(
      pad + (size.width - 2 * pad) * i / (values.length - 1),
      pad + (size.height - 2 * pad) * (1 - values[i].clamp(0, 1)),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i);
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final rect = Offset.zero & size;
    final area = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [from.withValues(alpha: 0.2), from.withValues(alpha: 0)],
        ).createShader(rect),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [from, to]).createShader(rect),
    );
    canvas.drawCircle(at(values.length - 1), 4, Paint()..color = from);
  }

  @override
  bool shouldRepaint(_Trend old) => old.values != values || old.from != from;
}
