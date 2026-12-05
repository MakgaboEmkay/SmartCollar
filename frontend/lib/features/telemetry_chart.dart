import 'package:flutter/material.dart';

import '../data/models.dart';

class TelemetryTrend extends StatelessWidget {
  const TelemetryTrend({
    required this.title,
    required this.unit,
    required this.color,
    required this.readings,
    required this.valueFor,
    super.key,
  });

  final String title;
  final String unit;
  final Color color;
  final List<Telemetry> readings;
  final num? Function(Telemetry) valueFor;

  @override
  Widget build(BuildContext context) {
    final values = readings.map(valueFor).whereType<num>().toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAF8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(unit, style: Theme.of(context).textTheme.labelSmall),
          if (values.isNotEmpty)
            Text(
              'Observed range ${values.reduce((a, b) => a < b ? a : b)}–'
              '${values.reduce((a, b) => a > b ? a : b)} $unit',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 80,
            width: double.infinity,
            child: values.length < 2
                ? Center(
                    child: Text(
                      values.isEmpty ? 'No readings' : 'Not enough history',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : CustomPaint(
                    painter: _TrendPainter(values: values, color: color),
                  ),
          ),
          if (values.isNotEmpty)
            Text(
              'Latest ${values.last} $unit',
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.values, required this.color});

  final List<num> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFFE5EAE5)
      ..strokeWidth = 1;
    for (var row = 0; row < 3; row++) {
      final y = size.height * row / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    var low = values.reduce((a, b) => a < b ? a : b).toDouble();
    var high = values.reduce((a, b) => a > b ? a : b).toDouble();
    if (low == high) {
      low -= 1;
      high += 1;
    }
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final fraction = (values[i].toDouble() - low) / (high - low);
      points.add(Offset(x, size.height - (fraction * size.height)));
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    for (final point in [points.first, points.last]) {
      canvas.drawCircle(point, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
