import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/analytics.dart';
import '../domain/format.dart';
import '../theme/theme.dart';

void _paintText(
  Canvas canvas,
  String text,
  Offset anchor, {
  TextAlign align = TextAlign.center,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = switch (align) {
    TextAlign.right || TextAlign.end => anchor.dx - painter.width,
    TextAlign.left || TextAlign.start => anchor.dx,
    _ => anchor.dx - painter.width / 2,
  };
  painter.paint(
    canvas,
    Offset(math.max(0, dx), anchor.dy - painter.height / 2),
  );
}

/// Stacked daily bars: resisted (teal) with slips (amber) on top.
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.buckets});
  final List<DayBucket> buckets;

  @override
  Widget build(BuildContext context) {
    final total = buckets.fold<int>(0, (sum, b) => sum + b.total);
    return Semantics(
      label:
          'Bar chart of daily cravings over ${buckets.length} days, $total in total',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 190,
            width: double.infinity,
            child: CustomPaint(painter: _TrendPainter(buckets)),
          ),
          const SizedBox(height: Spacing.sm),
          const Row(
            children: [
              _Swatch(AppColors.primary, 'Resisted'),
              _Swatch(AppColors.warning, 'Slips'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: Spacing.md),
    child: Row(
      spacing: Spacing.sm,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: FontSizes.small,
          ),
        ),
      ],
    ),
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.buckets);
  final List<DayBucket> buckets;

  static const padLeft = 28.0, padTop = 8.0, padBottom = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = math.max(
      1,
      buckets.fold<int>(0, (m, b) => math.max(m, b.total)),
    );
    final plotWidth = math.max(0.0, size.width - padLeft);
    final plotHeight = size.height - padTop - padBottom;
    final base = padTop + plotHeight;
    final slot = buckets.isNotEmpty ? plotWidth / buckets.length : 0.0;
    final barWidth = math.max(1.0, slot * 0.7);
    final labelEvery = math.max(1, (buckets.length / 7).ceil());

    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (final t in {0, (maxValue / 2).ceil(), maxValue}) {
      final y = base - (t / maxValue) * plotHeight;
      canvas.drawLine(Offset(padLeft, y), Offset(size.width, y), grid);
      _paintText(canvas, '$t', Offset(padLeft - 6, y), align: TextAlign.right);
    }

    final resistedPaint = Paint()..color = AppColors.primary;
    final slipPaint = Paint()..color = AppColors.warning;
    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final x = padLeft + i * slot + (slot - barWidth) / 2;
      final rh = (b.resisted / maxValue) * plotHeight;
      final sh = (b.slips / maxValue) * plotHeight;
      if (rh > 0) {
        canvas.drawRect(
          Rect.fromLTWH(x, base - rh, barWidth, rh),
          resistedPaint,
        );
      }
      if (sh > 0) {
        canvas.drawRect(
          Rect.fromLTWH(x, base - rh - sh, barWidth, sh),
          slipPaint,
        );
      }
      if (i % labelEvery == 0) {
        _paintText(canvas, b.label, Offset(x + barWidth / 2, size.height - 8));
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}

/// Cravings by hour of day; the peak is bright, danger windows get amber ticks.
class HazardChart extends StatelessWidget {
  const HazardChart({
    super.key,
    required this.buckets,
    required this.dangerHours,
    required this.peakHour,
  });
  final List<HourBucket> buckets; // exactly 24
  final Set<int> dangerHours;
  final int? peakHour;

  @override
  Widget build(BuildContext context) => Semantics(
    label: peakHour == null
        ? 'Hour of day chart with no cravings logged yet'
        : 'Hour of day chart. The peak is at ${pad2(peakHour!)}:00.',
    excludeSemantics: true,
    child: SizedBox(
      height: 170,
      width: double.infinity,
      child: CustomPaint(
        painter: _HazardPainter(buckets, dangerHours, peakHour),
      ),
    ),
  );
}

class _HazardPainter extends CustomPainter {
  _HazardPainter(this.buckets, this.dangerHours, this.peakHour);
  final List<HourBucket> buckets;
  final Set<int> dangerHours;
  final int? peakHour;

  static const padTop = 8.0,
      padBottom = 34.0; // room for danger-window ticks and hour labels

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = math.max(
      1,
      buckets.fold<int>(0, (m, b) => math.max(m, b.total)),
    );
    final plotHeight = size.height - padTop - padBottom;
    final base = padTop + plotHeight;
    final slot = size.width / 24;
    final barWidth = math.max(1.0, slot * 0.7);

    canvas.drawLine(
      Offset(0, base),
      Offset(size.width, base),
      Paint()
        ..color = AppColors.border
        ..strokeWidth = 1,
    );
    for (final b in buckets) {
      final x = b.hour * slot + (slot - barWidth) / 2;
      final h = (b.total / maxValue) * plotHeight;
      if (h > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, base - h, barWidth, h),
            const Radius.circular(2),
          ),
          Paint()
            ..color = b.hour == peakHour
                ? AppColors.primary
                : AppColors.primaryDim,
        );
      }
      if (dangerHours.contains(b.hour)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, base + 4, barWidth, 4),
            const Radius.circular(1),
          ),
          Paint()..color = AppColors.warning,
        );
      }
      if (b.hour % 6 == 0) {
        _paintText(
          canvas,
          '${pad2(b.hour)}:00',
          Offset(x + barWidth / 2, size.height - 8),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HazardPainter old) => true;
}
