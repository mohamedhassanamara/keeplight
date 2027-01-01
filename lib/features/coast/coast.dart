import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/draw.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../debug/demo.dart';
import '../../domain/game.dart';
import 'lighthouse.dart';
import 'returned.dart';
import 'sky.dart';

/// What the coast looks like for one user at one moment.
@immutable
class CoastState {
  const CoastState({
    this.days = 0,
    this.lanterns = 0,
    this.returned = const {},
    this.mist = 0,
    this.coast = ShopItem.coastHome,
    this.house = ShopItem.houseClassic,
  });

  /// Smoke-free days: they clear the air.
  final int days;

  /// Cravings ridden out: each one is a light on the shore.
  final int lanterns;
  final Set<Returned> returned;

  /// 0..1, a passing mist after a slip.
  final double mist;
  final ShopItem coast;
  final ShopItem house;

  /// 0 at the start, near 1 after three months.
  double get clear => 1 - math.exp(-days / 27);

  @override
  bool operator ==(Object other) =>
      other is CoastState &&
      other.days == days &&
      other.lanterns == lanterns &&
      other.returned.length == returned.length &&
      other.mist == mist &&
      other.coast == coast &&
      other.house == house;

  @override
  int get hashCode =>
      Object.hash(days, lanterns, returned.length, mist, coast, house);
}

/// What an SOS session does to the scene. All values are 0..1 unless noted.
class Weather {
  const Weather({
    this.storm = 0,
    this.lamp = .35,
    this.part = 0,
    this.lanternFall = 1,
    this.turn = 0,
  });
  static const calm = Weather();

  /// How close and strong the storm is.
  final double storm;

  /// How wide the lamp shines: the breath.
  final double lamp;

  /// The clouds move apart from the lamp.
  final double part;

  /// The newest lantern on its way down to the shore.
  final double lanternFall;

  /// How far the lens was turned by hand, in radians.
  final double turn;
}

/// The hour of the day, or the one a demo asks for.
double sceneHour() {
  final asked = Demo.option('hour');
  if (asked is num) return asked.toDouble();
  final n = DateTime.now();
  return n.hour + n.minute / 60;
}

/// The living coast. [horizon] is where the sea starts, as a part of the
/// height.
class CoastView extends StatefulWidget {
  const CoastView({
    super.key,
    required this.state,
    this.horizon = .56,
    this.weather,
    this.hour,
    this.zoom = 1,
    this.center = 0,
    this.animate = true,
    this.pace,
  });
  final CoastState state;
  final double horizon;

  /// Drives the scene during SOS; repaint comes from the notifier.
  final ValueNotifier<Weather>? weather;
  final double? hour;
  final double zoom;

  /// 1 brings the lamp to the middle of the view.
  final double center;
  final bool animate;

  /// How long one change takes, when looking back day by day.
  final Duration? pace;

  /// Where the lamp is, in a view of [size].
  static Offset lampIn(
    Size size,
    double horizon, [
    double zoom = 1,
    double center = 0,
  ]) {
    final k = size.width / 390 * zoom;
    final o = _origin(size, horizon, zoom, center);
    return o + CoastPainter.lamp * k;
  }

  /// Where the newest of [n] lanterns stands, in a view of [size].
  static Offset newestLanternIn(
    Size size,
    double horizon,
    int n,
    double zoom,
    double center,
  ) {
    final (foot, up) = CoastPainter.lanternSpot(math.min(n, 72) - 1, n);
    return _origin(size, horizon, zoom, center) +
        (foot - Offset(0, up)) * (size.width / 390 * zoom);
  }

  static Offset _origin(Size size, double horizon, double zoom, double center) {
    final k = size.width / 390 * zoom;
    // Zooming keeps the lighthouse in view.
    final x = (size.width - 390 * k) * .86;
    final middle = size.width / 2 - CoastPainter.lamp.dx * k;
    return Offset(lerp(x, middle, center), size.height * horizon);
  }

  @override
  State<CoastView> createState() => _CoastViewState();
}

class _CoastViewState extends State<CoastView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final SceneClock _clock = SceneClock(this);
  late final AnimationController _change = AnimationController(
    vsync: this,
    duration: Motion.scene,
    value: 1,
  );
  late CoastState _from = widget.state;
  Timer? _minute;
  late double _hour = widget.hour ?? sceneHour();
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => _time());
  }

  void _time() {
    if (mounted) setState(() => _hour = widget.hour ?? sceneHour());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  void _run() => _clock.run(
    widget.animate &&
        _awake &&
        !Motion.reduced(context) &&
        TickerMode.valuesOf(context).enabled,
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _awake = state == AppLifecycleState.resumed;
    if (_awake) _time();
    _run();
  }

  @override
  void didUpdateWidget(CoastView old) {
    super.didUpdateWidget(old);
    if (old.hour != widget.hour) _hour = widget.hour ?? sceneHour();
    if (old.state != widget.state) {
      _from = old.state;
      _change.duration = widget.pace ?? Motion.fade(context, Motion.scene);
      unawaited(_change.forward(from: 0));
    }
    _run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minute?.cancel();
    _clock.dispose();
    _change.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    // The clock and battery stay readable on this sky.
    value: SkyInk.at(_hour, widget.state.coast).top.computeLuminance() < .3
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Semantics(
      image: true,
      label: coastDescription(widget.state),
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            size: Size.infinite,
            painter: CoastPainter(
              clock: _clock,
              change: _change,
              from: _from,
              to: widget.state,
              hour: _hour,
              horizon: widget.horizon,
              zoom: widget.zoom,
              center: widget.center,
              weather: widget.weather,
            ),
          ),
        ),
      ),
    ),
  );
}

String coastDescription(CoastState s) {
  final air = s.clear < .15
      ? tr('A small coast in thick smog. The lighthouse is on.')
      : s.clear < .6
      ? tr('A small coast. The smog is thinning and the first stars show.')
      : tr('A clear coast with stars, lit windows and calm water.');
  return '$air ${trn(s.lanterns, '{n} lantern on the shore.', '{n} lanterns on the shore.')}';
}

class CoastPainter extends CustomPainter {
  CoastPainter({
    required this.clock,
    required this.change,
    required this.from,
    required this.to,
    required this.hour,
    required this.horizon,
    required this.zoom,
    this.center = 0,
    this.weather,
  }) : super(repaint: Listenable.merge([clock, change, ?weather]));

  final SceneClock clock;
  final Animation<double> change;
  final CoastState from, to;
  final double hour, horizon, zoom, center;
  final ValueNotifier<Weather>? weather;

  // All positions are in a world 390 wide, with y = 0 at the horizon.
  static const lamp = Offset(292, -168);
  static const _base = Offset(292, -34);

  /// The shore from the headland down to the front left. Lanterns stand on it.
  static final shore = Path()
    ..moveTo(236, -2)
    ..cubicTo(226, 26, 262, 44, 250, 70)
    ..cubicTo(236, 98, 150, 92, 92, 116)
    ..cubicTo(50, 134, 20, 150, -30, 156);
  static final ui.PathMetric _way =
      (Path()
            ..moveTo(297, -30)
            ..cubicTo(309, -14, 327, 9, 312, 41)
            ..cubicTo(298, 76, 242, 115, 224, 176))
          .computeMetrics()
          .first;
  static final ui.PathMetric _shore = shore.computeMetrics().first;

  @override
  void paint(Canvas canvas, Size size) {
    final m = Motion.change.transform(change.value);
    final w = weather?.value ?? Weather.calm;
    final t = clock.time;
    final clear = lerp(from.clear, to.clear, m);
    final mist = lerp(from.mist, to.mist, m);
    var ink = SkyInk.at(hour, to.coast);
    if (from.coast != to.coast && m < 1) {
      ink = SkyInk.lerp(SkyInk.at(hour, from.coast), ink, m);
    }
    final storm = w.storm;
    final k = size.width / 390 * zoom;
    final origin = CoastView._origin(size, horizon, zoom, center);
    // The visible world.
    final left = -origin.dx / k, right = (size.width - origin.dx) / k;
    final topY = -origin.dy / k, bottom = (size.height - origin.dy) / k;

    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(k);

    _sky(canvas, ink, left, right, topY, clear, storm, t);
    if (to.coast == ShopItem.coastNorth) _aurora(canvas, ink, clear, storm, t);
    _farLand(canvas, ink, left, clear);
    _sea(canvas, ink, left, right, bottom, clear, storm, t);
    _reflection(canvas, ink, w, t);
    _returned(canvas, ink, t, m, sea: true);
    _smog(canvas, ink, left, right, topY, clear, mist, t, back: true);
    _village(canvas, ink, clear, t);
    _beam(canvas, ink, w, clear, t);
    _headland(canvas, ink, left, right, bottom, clear);
    drawLighthouse(canvas, _base, to.house, ink.night, on: true);
    _halo(canvas, ink, w, t);
    _returned(canvas, ink, t, m, sea: false);
    _lanterns(canvas, ink, w, t, m);
    if (to.coast == ShopItem.coastWinter) _snow(canvas, left, right, topY, t);
    _smog(canvas, ink, left, right, topY, clear, mist, t, back: false);
    if (storm > .01) _clouds(canvas, ink, left, right, topY, w, t);
    if (storm > .15) _rain(canvas, left, right, topY, bottom, w, t);
    canvas.restore();
  }

  void _sky(
    Canvas c,
    SkyInk ink,
    double l,
    double r,
    double top,
    double clear,
    double storm,
    double t,
  ) {
    final dull = (1 - clear) * .42;
    final dark = storm * .55;
    Color s(Color x) => mix(mix(x, ink.smog, dull), ink.cloud, dark);
    c.drawRect(
      Rect.fromLTRB(l, top, r, 2),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, math.max(top, -420)),
          Offset.zero,
          [s(ink.top), s(ink.mid), s(ink.low)],
          const [0, .58, 1],
        ),
    );
    final show = ink.night * ramp(clear, .04, .75) * (1 - storm);
    if (show > .02) {
      final g = Glows();
      final n = (24 + 96 * clear).round();
      for (var i = 0; i < n; i++) {
        final y = -70 - noise(i, 2) * 380;
        if (y < top) continue;
        final tw = .62 + .38 * math.sin(t * (.6 + noise(i, 5)) + i * 2.1);
        g.add(
          Offset(l + noise(i, 1) * (r - l), y),
          1.4 + 2.4 * noise(i, 3) * noise(i, 4),
          const Color(0xFFFFF6DE).withValues(
            alpha: (show * tw * (.45 + .55 * noise(i, 6))).clamp(0, 1),
          ),
        );
      }
      g.paint(c);
    }
    // The moon by night, the sun by day, on the same slow arc.
    final sun = 1 - ink.night;
    final arc = ((hour + (hour < 12 ? 24 : 0) - 18) / 12).clamp(0.0, 1.0);
    final x = sun > .55 ? lerp(30, 230, (hour - 6) / 13) : lerp(40, 170, arc);
    final y = sun > .55
        ? -110 - 190 * math.sin(((hour - 6) / 13).clamp(0, 1) * math.pi)
        : -190 - 90 * math.sin(arc * math.pi);
    final a = (.25 + .75 * clear) * (1 - storm);
    final body = sun > .55 ? const Color(0xFFFFEFC9) : const Color(0xFFF2EBD8);
    (Glows()..add(Offset(x, y), 62, body.withValues(alpha: .3 * a))).paint(c);
    c.drawCircle(Offset(x, y), 15, fillOf(body.withValues(alpha: a)));
    if (sun <= .55) {
      c
        ..drawCircle(
          Offset(x - 4, y - 3),
          3,
          fillOf(const Color(0xFFD9D2BF).withValues(alpha: a)),
        )
        ..drawCircle(
          Offset(x + 5, y + 4),
          2.2,
          fillOf(const Color(0xFFD9D2BF).withValues(alpha: a)),
        );
    }
  }

  void _aurora(Canvas c, SkyInk ink, double clear, double storm, double t) {
    final a = ink.night * (.2 + .8 * clear) * (1 - storm) * .5;
    if (a < .02) return;
    for (var b = 0; b < 3; b++) {
      final p = Path();
      final y0 = -250.0 - b * 34;
      p.moveTo(-60, y0);
      for (var x = -60.0; x <= 450; x += 15) {
        p.lineTo(x, y0 + 20 * math.sin(x * .013 + t * .16 + b * 1.7));
      }
      for (var x = 450.0; x >= -60; x -= 15) {
        p.lineTo(x, y0 - 74 + 16 * math.sin(x * .017 + t * .12 + b));
      }
      c.drawPath(
        p..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, y0 - 80),
            Offset(0, y0 + 20),
            [
              const Color(0x007FE3B8),
              Color.lerp(
                const Color(0xFF7FE3B8),
                const Color(0xFF6FC7E0),
                b / 2,
              )!.withValues(alpha: a * .55),
              const Color(0x007FE3B8),
            ],
            const [0, .82, 1],
          ),
      );
    }
  }

  void _farLand(Canvas c, SkyInk ink, double l, double clear) {
    final far = mix(ink.far, ink.smog, (1 - clear) * .6);
    c
      ..drawPath(
        smooth([l, 0, l, -26, 20, -34, 70, -22, 120, -30, 170, -10, 206, 0])
          ..lineTo(l, 0),
        fillOf(mix(far, ink.low, .35)),
      )
      ..drawPath(
        smooth([l, 1, l, -12, 40, -20, 96, -16, 140, -18, 176, -4, 190, 1])
          ..lineTo(l, 1),
        fillOf(far),
      );
  }

  void _sea(
    Canvas c,
    SkyInk ink,
    double l,
    double r,
    double bottom,
    double clear,
    double storm,
    double t,
  ) {
    final murk = (1 - clear) * .5;
    final near = mix(
      mix(ink.deep, ink.smog, murk * .55),
      ink.cloud,
      storm * .5,
    );
    final top = mix(mix(ink.sea, ink.smog, murk), ink.cloud, storm * .6);
    c.drawRect(
      Rect.fromLTRB(l, 0, r, math.max(bottom, 1)),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 230), [
          top,
          near,
        ]),
    );
    // Waves: long, low lines, closer and larger towards the front.
    final crest = mix(ink.low, const Color(0xFFFFFFFF), .3);
    for (var i = 0; i < 9; i++) {
      final f = i / 8;
      final y = 7 + 215 * math.pow(f, 1.5);
      if (y > bottom + 12) break;
      final amp = (.7 + 3.4 * f) * (1 + storm * 2.6);
      final len = 26 + 62 * f;
      final speed = (.35 + .3 * f) * (1 + storm * 1.3);
      final p = Path();
      for (var x = l - 10; x <= r + 10; x += 9 + 7 * f) {
        final yy =
            y +
            amp * math.sin(x / len * 2 + t * speed + i * 1.9) +
            amp * .5 * math.sin(x / len * 3.3 - t * speed * .7 + i);
        x == l - 10 ? p.moveTo(x, yy) : p.lineTo(x, yy);
      }
      if (storm > .02 || i > 3) {
        final body = Path.from(p)
          ..lineTo(r + 20, bottom + 40)
          ..lineTo(l - 20, bottom + 40)
          ..close();
        c.drawPath(body, fillOf(near.withValues(alpha: .16 + .22 * storm)));
      }
      c.drawPath(
        p,
        lineOf(
          crest.withValues(
            alpha: (.1 + .14 * clear + .2 * storm) * (1 - f * .3),
          ),
          .9 + 1.3 * f,
        ),
      );
    }
  }

  void _reflection(Canvas c, SkyInk ink, Weather w, double t) {
    final a = (.2 + .8 * ink.night) * (.25 + .75 * w.lamp);
    for (var i = 0; i < 12; i++) {
      final y = 5.0 + i * 5.4;
      final wob = math.sin(t * 1.1 + i * 1.7);
      final half = (4 + i * 1.6) * (.7 + .3 * math.sin(t * .9 + i * 2.6));
      final x = 212 - i * 2.4 + wob * 3;
      c.drawLine(
        Offset(x - half, y),
        Offset(x + half, y),
        lineOf(
          const Color(0xFFFFD88F).withValues(alpha: a * .55 * (1 - i / 13)),
          1.8,
        ),
      );
    }
  }

  void _village(Canvas c, SkyInk ink, double clear, double t) {
    final wall = mix(mix(ink.land, ink.far, .5), ink.smog, (1 - clear) * .35);
    final roof = mix(wall, const Color(0xFF0B1722), .35);
    const homes = [
      (14.0, 15.0, 17.0),
      (34.0, 18.0, 23.0),
      (57.0, 13.0, 15.0),
      (74.0, 17.0, 27.0),
      (95.0, 15.0, 18.0),
      (114.0, 18.0, 21.0),
      (136.0, 13.0, 14.0),
    ];
    // Two windows are lit from the first day; the village wakes up slowly.
    final lit = 2 + 19 * clear;
    var n = 0;
    final g = Glows();
    for (final (x, w, h) in homes) {
      c
        ..drawRect(Rect.fromLTWH(x, -7 - h, w, h + 5), fillOf(wall))
        ..drawPath(
          poly([x - 2, -7 - h, x + w / 2, -16 - h, x + w + 2, -7 - h]),
          fillOf(roof),
        );
      for (var row = 0; row < (h > 20 ? 2 : 1); row++) {
        for (var col = 0; col < 2; col++) {
          final order = noise(n * 7 + 3, 9) * 21;
          n++;
          final on = ramp(lit - order, 0, 1.5) * (.25 + .75 * ink.night);
          final at = Offset(x + w * (.3 + .42 * col), -h - 1 + row * 9.0);
          c.drawRect(
            Rect.fromCenter(center: at, width: 3.1, height: 4.2),
            fillOf(mix(roof, const Color(0xFFFFD27A), on)),
          );
          if (on > .1) {
            g.add(at, 9, const Color(0xFFFFC55C).withValues(alpha: .34 * on));
          }
        }
      }
    }
    g.paint(c);
  }

  void _beam(Canvas c, SkyInk ink, Weather w, double clear, double t) {
    // The lamp turns slowly; what we see is its two beams from the side.
    final turn = t * .42 + w.turn;
    final strength =
        (.28 + .72 * ink.night) * (.4 + .6 * w.lamp) * (1 - .35 * w.storm);
    for (final side in const [0.0, math.pi]) {
      final x = math.cos(turn + side), z = math.sin(turn + side);
      final length = 330 * x.abs() + 24;
      final dir = x.sign;
      final spread = 13 + 26 * (z * .5 + .5);
      final a = strength * (.24 + .16 * z) * (.55 + .45 * x.abs());
      if (a <= .01) continue;
      c.drawPath(
        poly([
          lamp.dx,
          lamp.dy - 3,
          lamp.dx + dir * length,
          lamp.dy - spread - 8,
          lamp.dx + dir * length,
          lamp.dy + spread - 8,
          lamp.dx,
          lamp.dy + 3,
        ]),
        Paint()
          ..shader = ui.Gradient.linear(
            lamp,
            Offset(lamp.dx + dir * length, lamp.dy),
            [
              const Color(0xFFFFE2A6).withValues(alpha: a),
              const Color(0xFFFFE2A6).withValues(alpha: a * .32),
              const Color(0x00FFE2A6),
            ],
            const [0, .45, 1],
          ),
      );
    }
  }

  void _halo(Canvas c, SkyInk ink, Weather w, double t) {
    final flick = 1 + .02 * math.sin(t * 3.1) + .015 * math.sin(t * 7.3);
    final n = .45 + .55 * math.max(ink.night, w.storm);
    final r = (34 + 118 * w.lamp) * flick;
    Glows()
      ..add(lamp, r, const Color(0xFFFFC55C).withValues(alpha: .5 * n))
      ..add(lamp, r * .45, const Color(0xFFFFE6B0).withValues(alpha: .75 * n))
      ..paint(c);
    c.drawCircle(lamp, 5.2, fillOf(const Color(0xFFFFF4D6)));
  }

  void _headland(
    Canvas c,
    SkyInk ink,
    double l,
    double r,
    double bottom,
    double clear,
  ) {
    final land = mix(ink.land, ink.smog, (1 - clear) * .28);
    final light = mix(land, ink.low, .16);
    final dark = mix(land, const Color(0xFF05101A), .35);
    // The headland with the lighthouse.
    final rock = Path()
      ..moveTo(212, 3)
      ..cubicTo(226, -4, 226, -24, 246, -30)
      ..cubicTo(276, -38, 320, -37, 350, -30)
      ..cubicTo(372, -26, 392, -34, r + 30, -40)
      ..lineTo(r + 30, bottom + 40)
      ..lineTo(l - 30, bottom + 40)
      ..lineTo(l - 30, 158);
    // The front shore, the other way round.
    rock
      ..cubicTo(20, 150, 50, 134, 92, 116)
      ..cubicTo(150, 92, 236, 98, 250, 70)
      ..cubicTo(262, 44, 226, 26, 236, 8)
      ..close();
    c.drawPath(rock, fillOf(land));
    // A darker face towards the water gives it weight.
    c.drawPath(
      Path()
        ..moveTo(212, 3)
        ..cubicTo(226, -4, 226, -24, 246, -30)
        ..cubicTo(250, -14, 262, 0, 256, 14)
        ..cubicTo(254, 30, 276, 46, 262, 74)
        ..cubicTo(252, 98, 170, 104, 104, 124)
        ..cubicTo(60, 138, 20, 156, l - 30, 164)
        ..lineTo(l - 30, 158)
        ..cubicTo(20, 150, 50, 134, 92, 116)
        ..cubicTo(150, 92, 236, 98, 250, 70)
        ..cubicTo(262, 44, 226, 26, 236, 8)
        ..close(),
      fillOf(dark),
    );
    // The path up to the door.
    c.drawPath(
      Path()
        ..moveTo(294, -34)
        ..cubicTo(306, -14, 322, 10, 306, 40)
        ..cubicTo(290, 74, 232, 112, 214, 176)
        // On past the front edge, for views that show more of the land.
        ..cubicTo(200, 226, 184, 330, 180, 560)
        ..lineTo(220, 560)
        ..cubicTo(220, 330, 222, 226, 234, 176)
        ..cubicTo(252, 118, 306, 78, 318, 42)
        ..cubicTo(332, 8, 314, -16, 300, -34)
        ..close(),
      fillOf(light),
    );
  }

  static const _onShore = 34;

  /// Foot and height of lantern [i] when [n] are lit in all.
  static (Offset, double) lanternSpot(int i, int n) {
    final shown = math.min(n, 72);
    // Fill the shore evenly, whatever the number.
    final row = math.min(shown, _onShore);
    final Offset p;
    if (i < _onShore) {
      final f = row < 8 ? .3 + .08 * i : .04 + .9 * (i + .5) / row;
      p = _shore.getTangentForOffset(_shore.length * f)!.position;
    } else {
      // The shore is full: now the way up to the door, on both sides.
      final j = i - _onShore;
      final f =
          .06 + .9 * (j ~/ 2 + .5) / ((n > 72 ? 38 : shown - _onShore) / 2);
      final at = _way.getTangentForOffset(_way.length * f.clamp(0, 1))!;
      p = at.position + Offset(j.isEven ? -13.0 - 5 * f : 7.0 + 5 * f, 0);
    }
    final near = ramp(p.dy, 0, 150);
    return (
      p + Offset(3 + 5 * noise(i, 11), 3 + 5 * noise(i, 13)),
      7 + 9 * near + 3 * noise(i, 12),
    );
  }

  void _lanterns(Canvas c, SkyInk ink, Weather w, double t, double m) {
    final n = to.lanterns, before = math.min(from.lanterns, n);
    if (n == 0) return;
    final shown = math.min(n, 72);
    final g = Glows();
    final posts = lineOf(mix(ink.land, const Color(0xFF05101A), .55), 1.1);
    final glow = .35 + .65 * math.max(ink.night, w.storm * .8);
    for (var i = 0; i < shown; i++) {
      final (foot, up) = lanternSpot(i, n);
      final near = ramp(foot.dy, 5, 155);
      final isNew = n > before && i >= shown - (n - before).clamp(0, shown);
      final last = isNew && i == shown - 1 && weather != null;
      final born = last ? w.lanternFall : (isNew ? m : 1.0);
      if (born <= 0) continue;
      final head = last && born < 1
          ? Offset.lerp(
                  lamp,
                  foot - Offset(0, up),
                  Curves.easeInOut.transform(born),
                )! -
                Offset(0, 46 * math.sin(born * math.pi))
          : foot - Offset(0, up);
      if (!last || born >= 1) c.drawLine(foot, head, posts);
      final fl = 1 + .1 * math.sin(t * (1.6 + noise(i, 7)) + i);
      final size = (2 + 2 * near) * (last ? 2.6 - 1.6 * ramp(born, .8, 1) : 1);
      g
        ..add(
          head,
          size * 4.3 * fl,
          const Color(0xFFFFB43D).withValues(
            alpha: last && born < 1
                ? .7 * math.min(1, born * 6)
                : .42 * glow * born,
          ),
        )
        ..add(
          head,
          size * 1.9,
          const Color(0xFFFFEDC2).withValues(alpha: math.min(1, born * 6)),
        );
    }
    g.paint(c);
  }

  void _returned(
    Canvas c,
    SkyInk ink,
    double t,
    double m, {
    required bool sea,
  }) {
    for (final r in to.returned) {
      final place = returnedPlaces[r]!;
      if (place.sea != sea) continue;
      final fresh = from.returned.contains(r) ? 1.0 : m;
      c.save();
      c.translate(place.at.dx, place.at.dy);
      c.scale(place.size / 100);
      if (fresh < 1) {
        c.saveLayer(
          const Rect.fromLTRB(-90, -130, 90, 40),
          Paint()..color = Color.fromRGBO(0, 0, 0, fresh),
        );
      }
      drawReturned(c, r, t, ReturnedInk.of(ink));
      if (fresh < 1) c.restore();
      c.restore();
    }
  }

  void _smog(
    Canvas c,
    SkyInk ink,
    double l,
    double r,
    double top,
    double clear,
    double mist,
    double t, {
    required bool back,
  }) {
    final thick = math.pow(1 - clear, 1.25).toDouble();
    final amount = (thick * (back ? .92 : .6) + mist * .4).clamp(0.0, 1.0);
    if (amount < .02) return;
    final color = mix(ink.smog, const Color(0xFFB9CAD2), mist * (1 - thick));
    c.drawRect(
      Rect.fromLTRB(l, -210, r, 60),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, -210),
          const Offset(0, 60),
          [
            color.withValues(alpha: 0),
            color.withValues(alpha: .5 * amount),
            color.withValues(alpha: .62 * amount),
            color.withValues(alpha: 0),
          ],
          const [0, .45, .74, 1],
        ),
    );
    // Slow banks, each a stretched soft light.
    final n = back ? 7 : 5;
    for (var i = 0; i < n; i++) {
      final s = back ? 0 : 20;
      final width = 190 + 130 * noise(i, 21 + s);
      final span = r - l + width * 2;
      final x =
          l -
          width +
          (noise(i, 22 + s) * span + t * (2 + 3 * noise(i, 23))) % span;
      final y = -150 + 180 * noise(i, 24 + s);
      c
        ..save()
        ..translate(x, y)
        ..scale(1, .2 + .09 * noise(i, 25));
      (Glows()..add(Offset.zero, width, color.withValues(alpha: .62 * amount)))
          .paint(c);
      c.restore();
    }
  }

  void _snow(Canvas c, double l, double r, double top, double t) {
    final g = Glows();
    for (var i = 0; i < 46; i++) {
      final fall = (noise(i, 31) * 420 + t * (9 + 9 * noise(i, 32))) % 420;
      final x = l + noise(i, 33) * (r - l) + 9 * math.sin(t * .5 + i);
      g.add(
        Offset(x, -270 + fall),
        1.6 + 1.6 * noise(i, 34),
        const Color(0xFFFFFFFF)
            .withValues(alpha: .7 * math.sin(fall / 420 * math.pi)),
      );
    }
    g.paint(c);
  }

  void _clouds(
    Canvas c,
    SkyInk ink,
    double l,
    double r,
    double top,
    Weather w,
    double t,
  ) {
    final s = w.storm, open = Curves.easeInOutCubic.transform(w.part);
    // Three banks roll in from the sea, each lower and lighter than the last.
    for (var bank = 0; bank < 3; bank++) {
      final arrive = ramp(s, bank * .12, .55 + bank * .16);
      if (arrive <= 0) continue;
      final y = -356.0 + bank * 52 - 190 * (1 - arrive) - open * 60;
      final slide = -130 * (1 - arrive);
      final color = mix(
        mix(ink.cloud, const Color(0xFF0A141E), .5 - .16 * bank),
        const Color(0xFF7E95AC),
        .08 * bank,
      );
      // Opens from the lamp outwards, like a curtain with a soft edge.
      final gap = open * (300 + 60.0 * bank);
      final p = Path();
      void mass(double from, double to) {
        if (to <= from) return;
        p.addRect(Rect.fromLTRB(from, top - 10, to, y));
        for (var i = 0; i < (to - from) / 52 + 1; i++) {
          final rad = 46 + 26 * noise(i, 60 + bank);
          p.addOval(
            Rect.fromCenter(
              center: Offset(
                from + i * 52 + 7 * math.sin(t * .22 + i + bank * 2),
                y + 16 * noise(i, 50 + bank),
              ),
              width: rad * 2.3,
              height: rad * 1.35,
            ),
          );
        }
      }

      void edge(double x) {
        for (var v = y; v > top - 60; v -= 58) {
          p.addOval(
            Rect.fromCircle(
              center: Offset(x, v),
              radius: 44 + 20 * noise(v ~/ 58, 80 + bank),
            ),
          );
        }
      }

      if (open <= 0) {
        mass(l - 260 + slide + 130, r + 60);
      } else {
        mass(l - 700, lamp.dx - gap);
        mass(lamp.dx + gap, r + 700);
        edge(lamp.dx - gap);
        edge(lamp.dx + gap);
      }
      c.drawPath(
        p,
        fillOf(color.withValues(alpha: (.94 - .1 * bank) * (1 - open))),
      );
    }
  }

  void _rain(
    Canvas c,
    double l,
    double r,
    double top,
    double bottom,
    Weather w,
    double t,
  ) {
    final a = ramp(w.storm, .15, 1) * (1 - w.part);
    final n = (80 * a).round();
    if (n == 0) return;
    final points = Float32Points(n * 2);
    final h = bottom - (-250);
    for (var i = 0; i < n; i++) {
      final y = -250 + (noise(i, 71) * h + t * (260 + 120 * noise(i, 72))) % h;
      final x =
          l +
          (noise(i, 73) * (r - l + 80) + (y + 250) * .22) % (r - l + 80) -
          40;
      points
        ..set(i * 2, x, y)
        ..set(i * 2 + 1, x + 3.4, y + 15);
    }
    c.drawRawPoints(
      ui.PointMode.lines,
      points.data,
      lineOf(const Color(0xFFC6D8E4).withValues(alpha: .26 * a), 1.1),
    );
  }

  @override
  bool shouldRepaint(CoastPainter old) =>
      old.to != to ||
      old.from != from ||
      old.hour != hour ||
      old.horizon != horizon ||
      old.zoom != zoom ||
      old.center != center;
}
