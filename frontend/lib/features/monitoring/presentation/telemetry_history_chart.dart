import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/monitoring_models.dart';

class TelemetryHistoryChart extends StatelessWidget {
  const TelemetryHistoryChart({
    required this.title,
    required this.unit,
    required this.readings,
    required this.valueForReading,
    super.key,
  });

  final String title;
  final String unit;
  final List<TelemetryReadingResponse> readings;
  final double? Function(TelemetryReadingResponse) valueForReading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final samples = readings
        .map(
          (reading) => _TelemetrySample(
            measuredAt: reading.measuredAt,
            value: valueForReading(reading),
          ),
        )
        .toList(growable: false);
    final values = samples
        .map((sample) => sample.value)
        .whereType<double>()
        .toList(growable: false);

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '$unit · ${values.length} reported readings',
              style: theme.textTheme.bodySmall,
            ),
            if (values.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('No reported values in this range.'),
              )
            else ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 164,
                child: CustomPaint(
                  key: Key('monitoring.history.chart.$title'),
                  painter: _TelemetryChartPainter(
                    samples: samples,
                    color: theme.colorScheme.primary,
                    gridColor: theme.colorScheme.outlineVariant,
                    labelColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  size: Size.infinite,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Only reported readings are plotted; missing sensor values are not interpolated.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TelemetrySample {
  const _TelemetrySample({required this.measuredAt, required this.value});

  final DateTime measuredAt;
  final double? value;
}

class _TelemetryChartPainter extends CustomPainter {
  const _TelemetryChartPainter({
    required this.samples,
    required this.color,
    required this.gridColor,
    required this.labelColor,
  });

  final List<_TelemetrySample> samples;
  final Color color;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final values = samples
        .map((sample) => sample.value)
        .whereType<double>()
        .toList(growable: false);
    if (values.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }

    final left = 54.0;
    final right = size.width - 12;
    final top = 12.0;
    final bottom = size.height - 18;
    if (right <= left || bottom <= top) {
      return;
    }
    final plot = Rect.fromLTRB(left, top, right, bottom);
    final minimum = values.reduce(math.min);
    final maximum = values.reduce(math.max);
    final span = maximum == minimum
        ? math.max(maximum.abs() * 0.1, 1.0)
        : maximum - minimum;
    final lower = maximum == minimum ? minimum - span / 2 : minimum;
    final upper = maximum == minimum ? maximum + span / 2 : maximum;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var index = 0; index < 3; index++) {
      final y = plot.top + plot.height * index / 2;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    }

    _paintLabel(
      canvas,
      _formatChartNumber(upper),
      Offset(0, plot.top - 8),
      color: labelColor,
    );
    _paintLabel(
      canvas,
      _formatChartNumber(lower),
      Offset(0, plot.bottom - 8),
      color: labelColor,
    );

    final orderedSamples = [...samples]
      ..sort((first, second) => first.measuredAt.compareTo(second.measuredAt));
    final firstTime = orderedSamples.first.measuredAt;
    final lastTime = orderedSamples.last.measuredAt;
    final timeSpan = lastTime.difference(firstTime).inMicroseconds;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    Offset? previousPoint;

    for (final sample in orderedSamples) {
      final value = sample.value;
      if (value == null) {
        previousPoint = null;
        continue;
      }
      final timeOffset = timeSpan == 0
          ? 0.5
          : sample.measuredAt.difference(firstTime).inMicroseconds / timeSpan;
      final point = Offset(
        plot.left + plot.width * timeOffset,
        plot.bottom - (value - lower) / (upper - lower) * plot.height,
      );
      if (previousPoint != null) {
        canvas.drawLine(previousPoint, point, linePaint);
      }
      canvas.drawCircle(point, 4, pointPaint);
      previousPoint = point;
    }

    _paintLabel(
      canvas,
      _formatChartDate(firstTime),
      Offset(plot.left, plot.bottom + 3),
      color: labelColor,
    );
    _paintLabel(
      canvas,
      _formatChartDate(lastTime),
      Offset(plot.right - 72, plot.bottom + 3),
      color: labelColor,
    );
  }

  void _paintLabel(
    Canvas canvas,
    String text,
    Offset position, {
    required Color color,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 74);
    painter.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant _TelemetryChartPainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor;
}

String _formatChartNumber(double value) => value.toStringAsPrecision(4);

String _formatChartDate(DateTime value) {
  final local = value.toLocal();
  return '${local.month.toString().padLeft(2, '0')}/'
      '${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}
