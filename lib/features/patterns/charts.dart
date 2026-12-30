import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../domain/insights.dart';

/// Shared behaviour: press or drag to read one mark, shown in the line above.
class _Reader extends StatefulWidget {
  const _Reader({
    required this.count,
    required this.read,
    required this.rest,
    required this.height,
    required this.painter,
    required this.semantics,
  });
  final int count;
  final String Function(int) read;
  final String rest, semantics;
  final double height;
  final CustomPainter Function(int? at, double grown) painter;
  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  int? _at;

  void _pick(Offset p, double w) {
    var i = (p.dx / w * widget.count).floor().clamp(0, widget.count - 1);
    if (Directionality.of(context) == TextDirection.rtl) {
      i = widget.count - 1 - i;
    }
    if (i != _at) setState(() => _at = i);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semantics,
    child: ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text(
            _at == null ? widget.rest : widget.read(_at!),
            style: Type.small.copyWith(
              color: _at == null ? context.c.muted : context.c.text,
            ),
          ),
          LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition, box.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _pick(d.localPosition, box.maxWidth),
              child: Transform.flip(
                flipX: Directionality.of(context) == TextDirection.rtl,
                child: Glide(
                  from: 0,
                  value: 1,
                  duration: const Duration(milliseconds: 900),
                  curve: Motion.enter,
                  builder: (_, v, _) => CustomPaint(
                    size: Size(box.maxWidth, widget.height),
                    painter: widget.painter(_at, v),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// When cravings come, over the 24 hours.
class HoursChart extends StatelessWidget {
  const HoursChart(this.hours, {super.key, this.risky = const {}});
  final List<int> hours;
  final Set<int> risky;

  @override
  Widget build(BuildContext context) {
    final peak = hours.reduce(math.max);
    final style = Type.label.copyWith(color: context.c.muted, fontSize: 12);
    return Column(
      children: [
        _Reader(
          count: 24,
          height: 116,
          rest: tr('Touch an hour to read it.'),
          read: (h) => trn(
            hours[h],
            '{hour}: {n} craving',
            '{hour}: {n} cravings',
            {'hour': hourText(h)},
          ),
          semantics: tr('Cravings by hour. Most at {hour}.', {
            'hour': hourText(hours.indexOf(peak)),
          }),
          painter: (at, v) => _Bars(hours, risky, at, v, context.c),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final h in [0, 6, 12, 18, 24])
                Text(
                  hourText(h),
                  style: style,
                  textScaler: TextScaler.noScaling,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bars extends CustomPainter {
  _Bars(this.hours, this.risky, this.at, this.v, this.c);
  final List<int> hours;
  final Set<int> risky;
  final int? at;
  final double v;
  final Palette c;

  @override
  void paint(Canvas canvas, Size s) {
    final peak = math.max(1, hours.reduce(math.max));
    final step = s.width / 24;
    for (var h = 0; h < 24; h++) {
      final grown = ramp(v * 1.6 - h / 40, 0, 1);
      final height = hours[h] / peak * (s.height - 6) * grown;
      final color = at == h
          ? c.text
          : risky.contains(h)
          ? c.light
          : c.storm;
      if (hours[h] == 0) {
        canvas.drawCircle(
          Offset((h + .5) * step, s.height - 2),
          1.6,
          fillOf(at == h ? c.text : c.line),
        );
        continue;
      }
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(h * step + 1.5, s.height - height, step - 3, height),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        fillOf(color),
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.at != at || old.v != v || old.hours != hours || old.c != c;
}

/// How strong they were, day by day. Days nobody rated stay empty.
class StrengthChart extends StatelessWidget {
  const StrengthChart(this.days, {super.key});
  final List<DayStrength> days;

  @override
  Widget build(BuildContext context) {
    final style = Type.label.copyWith(color: context.c.muted, fontSize: 12);
    final rated = days.where((d) => d.average != null).length;
    return Column(
      children: [
        _Reader(
          count: days.length,
          height: 128,
          rest: tr(
            'Average strength each day, 1 to 5. Empty days were not rated.',
          ),
          read: (i) {
            final d = days[i];
            return d.average == null
                ? tr('{date}: no rating', {'date': dateText(d.day)})
                : tr('{date}: strength {s} of 5', {
                    'date': dateText(d.day),
                    's': d.average!.toStringAsFixed(1),
                  });
          },
          semantics: tr('Strength over {of} days, with ratings on {n}.', {
            'n': rated,
            'of': days.length,
          }),
          painter: (at, v) => _Dots(days, at, v, context.c),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(dateText(days.first.day), style: style),
              Text(tr('Today'), style: style),
            ],
          ),
        ),
      ],
    );
  }
}

class _Dots extends CustomPainter {
  _Dots(this.days, this.at, this.v, this.c);
  final List<DayStrength> days;
  final int? at;
  final double v;
  final Palette c;

  @override
  void paint(Canvas canvas, Size s) {
    double y(double strength) =>
        s.height - 8 - (strength - 1) / 4 * (s.height - 18);
    for (final n in [1.0, 3.0, 5.0]) {
      canvas.drawLine(
        Offset(0, y(n)),
        Offset(s.width, y(n)),
        lineOf(c.line, 1),
      );
    }
    final step = s.width / days.length;
    Offset? last;
    if (at != null) {
      final x = (at! + .5) * step;
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), lineOf(c.muted, 1));
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-8, -8, s.width * v + 8, s.height + 8));
    for (final (i, d) in days.indexed) {
      if (d.average == null) {
        last = null; // the line breaks where nothing is known
        continue;
      }
      final p = Offset((i + .5) * step, y(d.average!));
      if (last != null) canvas.drawLine(last, p, lineOf(c.storm, 2));
      last = p;
    }
    for (final (i, d) in days.indexed) {
      if (d.average == null) continue;
      final p = Offset((i + .5) * step, y(d.average!));
      canvas
        ..drawCircle(p, 6, fillOf(c.surface))
        ..drawCircle(p, 4.2, fillOf(i == at ? c.text : c.storm));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dots old) =>
      old.at != at || old.v != v || old.days != days || old.c != c;
}

/// A named count with its bar.
class CountRow extends StatelessWidget {
  const CountRow({
    super.key,
    required this.label,
    required this.value,
    required this.of,
    this.icon,
    this.text,
    this.color,
  });
  final String label;
  final int value, of;
  final IconData? icon;
  final String? text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          spacing: 14,
          children: [
            if (icon != null) Icon(icon, size: 24, color: c.muted),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 7,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(child: Text(label, style: Type.strong)),
                      Text(
                        text ?? number(value),
                        style: Type.small.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                  Glide(
                    from: 0,
                    value: of == 0 ? 0 : value / of,
                    builder: (_, v, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: v.clamp(.02, 1),
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: color ?? c.storm,
                          borderRadius:
                              const BorderRadiusDirectional.horizontal(
                                end: Radius.circular(4),
                              ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
