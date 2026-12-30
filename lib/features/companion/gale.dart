import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../domain/game.dart';

/// Gale's moods. There is deliberately no sad, sick or disappointed.
enum GaleMood { idle, curious, sleepy, encouraging, focused, proud }

/// Every joint. A mood is a target; the bird eases towards it.
class _Pose {
  _Pose({
    this.lean = 0,
    this.squash = 0,
    this.eye = 1,
    this.lookX = .25,
    this.lookY = 0,
    this.wing = 0,
    this.head = 0,
    this.beak = 0,
    this.tuft = 0,
    this.puff = 0,
    this.cheek = .5,
  });
  double lean, squash, eye, lookX, lookY, wing, head, beak, tuft, puff, cheek;

  // ignore: prefer_constructors_over_static_methods
  static _Pose of(GaleMood m) => switch (m) {
    GaleMood.idle => _Pose(),
    GaleMood.curious => _Pose(
      lean: .1,
      head: .22,
      lookX: .9,
      lookY: -.35,
      tuft: .5,
    ),
    GaleMood.sleepy => _Pose(eye: .1, squash: .07, puff: .5, tuft: -.35),
    GaleMood.encouraging => _Pose(
      wing: .75,
      head: -.05,
      beak: .5,
      tuft: .35,
      cheek: .9,
    ),
    GaleMood.focused => _Pose(eye: .86, lookY: .1, lookX: 0, puff: .15),
    GaleMood.proud => _Pose(
      lean: -.09,
      squash: -.05,
      puff: .85,
      wing: .22,
      lookY: -.3,
      beak: .25,
      cheek: 1,
      tuft: .6,
    ),
  };

  void toward(_Pose t, double k) {
    double m(double a, double b) => a + (b - a) * k;
    lean = m(lean, t.lean);
    squash = m(squash, t.squash);
    eye = m(eye, t.eye);
    lookX = m(lookX, t.lookX);
    lookY = m(lookY, t.lookY);
    wing = m(wing, t.wing);
    head = m(head, t.head);
    beak = m(beak, t.beak);
    puff = m(puff, t.puff);
    cheek = m(cheek, t.cheek);
  }
}

/// Gale, the seabird that keeps the light with you: breathes, blinks, looks
/// around, crouches before it moves, and its tuft always arrives last.
class Gale extends StatefulWidget {
  const Gale({
    super.key,
    this.mood = GaleMood.idle,
    this.outfit = ShopItem.outfitNone,
    this.size = 96,
    this.breath,
    this.onTap,
  });
  final GaleMood mood;
  final ShopItem outfit;
  final double size;

  /// During SOS Gale breathes with the user: 0 empty, 1 full.
  final double Function()? breath;
  final VoidCallback? onTap;

  @override
  State<Gale> createState() => _GaleState();
}

class _GaleState extends State<Gale> with SingleTickerProviderStateMixin {
  late final SceneClock _clock = SceneClock(this)..addListener(_step);
  late final _p = _Pose.of(widget.mood);
  final _random = math.Random();
  double _tuft = 0, _tuftSpeed = 0;
  double _blink = 1;
  late double _blinkAt = 4.4 + 2.5 * _random.nextDouble();
  double _glance = 0, _glanceAt = 6, _glanceNow = 0;
  double _crouch = 0, _poke = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = Motion.reduced(context);
    if (still) {
      _p.toward(_Pose.of(widget.mood), 1);
      _tuft = _Pose.of(widget.mood).tuft;
    }
    _clock.run(!still && TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(Gale old) {
    super.didUpdateWidget(old);
    if (old.mood == widget.mood) return;
    _crouch = 1; // anticipation: down first, then into the new pose
    if (Motion.reduced(context)) {
      _p.toward(_Pose.of(widget.mood), 1);
      _crouch = 0;
    }
  }

  void _step() {
    final dt = _clock.dt, t = _clock.time;
    final target = _Pose.of(widget.mood);
    _crouch = math.max(0, _crouch - dt * 4.5);
    _poke = math.max(0, _poke - dt * 1.6);
    if (_crouch < .45) _p.toward(target, 1 - math.exp(-dt * 8));
    // A loose spring: it overshoots and settles after everything else.
    final pull =
        target.tuft + _p.lean * 2 + .1 * math.sin(t * 1.2) - _crouch * .7;
    _tuftSpeed += ((pull - _tuft) * 60 - _tuftSpeed * 5) * dt;
    _tuft += _tuftSpeed * dt;
    if (t > _blinkAt) {
      final x = (t - _blinkAt) / .17;
      _blink = x < 1 ? (1 - math.sin(x * math.pi)).clamp(.05, 1) : 1;
      if (x >= 1) {
        // Sometimes twice in a row, as real birds do.
        _blinkAt =
            t +
            (_random.nextDouble() < .2
                ? .14
                : 2.4 + 3.6 * _random.nextDouble());
      }
    }
    if (t > _glanceAt) {
      _glance = _glance == 0 ? (_random.nextBool() ? .7 : -.9) : 0;
      _glanceAt = t + (_glance == 0 ? 3 + 5 * _random.nextDouble() : 1.1);
    }
    _glanceNow += (_glance - _glanceNow) * (1 - math.exp(-dt * 11));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GalePainter(this),
      ),
    );
    return Semantics(
      image: true,
      button: widget.onTap != null,
      label: tr('Gale, a small seabird'),
      child: widget.onTap == null
          ? ExcludeSemantics(child: art)
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _poke = 1;
                Feel.light();
                unawaited(Future.microtask(widget.onTap!));
              },
              child: ExcludeSemantics(child: art),
            ),
    );
  }
}

class _GalePainter extends CustomPainter {
  _GalePainter(this.s) : super(repaint: s._clock);
  final _GaleState s;

  static const _cream = Color(0xFFF8F1E1);
  static const _shade = Color(0xFFE3D6BE);
  static const _slate = Color(0xFF557587);
  static const _deep = Color(0xFF38566A);
  static const _beakC = Color(0xFFF2A147);
  static const _ink = Color(0xFF13222C);

  @override
  void paint(Canvas c, Size size) {
    final p = s._p, t = s._clock.time;
    c
      ..save()
      ..scale(size.width / 120);
    final own = s.widget.breath?.call();
    final breath = own == null ? .016 * math.sin(t * 1.9) : -.03 + .09 * own;
    final poke = s._poke * math.sin(s._poke * 18) * .07;
    final sq = p.squash + .13 * s._crouch + poke;

    c.drawOval(
      Rect.fromCenter(center: const Offset(60, 111), width: 56, height: 7),
      fillOf(_ink.withValues(alpha: .2)),
    );
    // Feet stay on the ground while the body moves.
    for (final x in const [50.0, 68.0]) {
      c
        ..drawLine(Offset(x, 98), Offset(x, 109), lineOf(_beakC, 3.6))
        ..drawPath(
          poly([x - 5, 110, x, 106.5, x + 6, 110], close: false),
          lineOf(_beakC, 3.6),
        );
    }
    c
      ..translate(60, 104)
      ..rotate(p.lean)
      ..scale(1 + sq + breath * .6, 1 - sq + breath);

    // Tail.
    c.drawPath(
      Path()
        ..moveTo(-26, -24)
        ..quadraticBezierTo(-44, -24, -52, -33)
        ..quadraticBezierTo(-47, -14, -24, -9)
        ..close(),
      fillOf(_deep),
    );
    // Body: one round drop.
    final w = 33 + 3.4 * p.puff;
    final body = Path()
      ..moveTo(0, -84)
      ..cubicTo(23, -84, w, -60, w, -34)
      ..cubicTo(w, -10, 19, -2, 0, -2)
      ..cubicTo(-19, -2, -w, -10, -w, -34)
      ..cubicTo(-w, -60, -23, -84, 0, -84)
      ..close();
    c
      ..drawPath(body, fillOf(_cream))
      ..save()
      ..clipPath(body)
      ..drawPath(
        Path()
          ..moveTo(-40, 0)
          ..lineTo(-40, -90)
          ..lineTo(6, -90)
          ..quadraticBezierTo(-25, -74, -21, -40)
          ..quadraticBezierTo(-20, -8, 12, 0)
          ..close(),
        fillOf(_shade),
      );
    // The slate cap.
    c
      ..drawPath(
        Path()
          ..moveTo(-40, -58)
          ..quadraticBezierTo(-14, -56 - p.head * 8, 2, -70)
          ..quadraticBezierTo(16, -80, 34, -78)
          ..lineTo(30, -100)
          ..lineTo(-40, -100)
          ..close(),
        fillOf(_slate),
      )
      ..restore();

    // Tuft.
    c
      ..save()
      ..translate(-3, -82)
      ..rotate(-.45 + s._tuft * .55);
    for (final (a, l) in const [(-.36, 13.0), (0.0, 18.0), (.36, 12.0)]) {
      c
        ..save()
        ..rotate(a)
        ..drawPath(
          Path()
            ..moveTo(-2.8, 2)
            ..quadraticBezierTo(-4.4, -l * .6, 0, -l)
            ..quadraticBezierTo(4.4, -l * .6, 2.8, 2)
            ..close(),
          fillOf(_slate),
        )
        ..restore();
    }
    c.restore();

    _wing(c, p, t);
    c
      ..save()
      ..clipPath(body);
    _face(c, p, cheeks: true);
    c.restore();
    _face(c, p, cheeks: false);
    _wear(c, t);
    if (s.widget.mood == GaleMood.sleepy) _dream(c, t);
    c.restore();
  }

  void _wing(Canvas c, _Pose p, double t) {
    final wave = s.widget.mood == GaleMood.encouraging
        ? .2 * math.sin(t * 7.5)
        : 0.0;
    c
      ..save()
      ..translate(-15, -46)
      ..rotate(p.wing * 1.9 + wave + s._poke * .5)
      ..drawPath(
        Path()
          ..moveTo(-6, -8)
          ..cubicTo(8, -13, 17, 0, 12, 14)
          ..cubicTo(7, 28, -7, 34, -20, 34)
          ..cubicTo(-14, 26, -17, 2, -6, -8)
          ..close(),
        fillOf(_slate),
      )
      ..drawPath(
        Path()
          ..moveTo(4, 13)
          ..quadraticBezierTo(-1, 23, -11, 27),
        lineOf(_deep, 2.6),
      )
      ..restore();
  }

  void _face(Canvas c, _Pose p, {required bool cheeks}) {
    if (cheeks) {
      for (final x in const [-7.5, 27.0]) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x + p.head * 5, -49 - p.head * 5),
            width: 8,
            height: 5,
          ),
          fillOf(const Color(0xFFF0A08B).withValues(alpha: .55 * p.cheek)),
        );
      }
      return;
    }
    final open = (p.eye * s._blink).clamp(.04, 1.0);
    final look = Offset(
      (p.lookX + s._glanceNow * (1 - p.lookX.abs())) * 2.1,
      p.lookY * 2 - p.head * 2,
    );
    for (final (x, y) in const [(1.0, -58.0), (21.0, -59.0)]) {
      final e = Offset(x + p.head * 5, y - p.head * 5);
      if (open < .24) {
        c.drawArc(
          Rect.fromCenter(center: e, width: 9.4, height: 6),
          .2,
          math.pi - .4,
          false,
          lineOf(_ink, 2.4),
        );
      } else {
        c
          ..drawOval(
            Rect.fromCenter(center: e + look, width: 8.6, height: 10.4 * open),
            fillOf(_ink),
          )
          ..drawCircle(
            e + look + const Offset(-1.5, -2.2),
            1.6 * open,
            fillOf(const Color(0xFFFFFFFF)),
          );
      }
    }
    c
      ..save()
      ..translate(12.5 + p.head * 5 + look.dx * .5, -51 - p.head * 5);
    if (p.beak > .1) {
      c.drawPath(
        poly([-5, 1, 6, 1.5, 1.5, 4 + 7 * p.beak]),
        fillOf(const Color(0xFFC97A2B)),
      );
    }
    c
      ..drawPath(
        Path()
          ..moveTo(-6, .4)
          ..quadraticBezierTo(1, -7.4, 10, .6)
          ..quadraticBezierTo(11.4, 3.6, 9, 4.4)
          ..quadraticBezierTo(2, 1.8, -6, .4)
          ..close(),
        fillOf(_beakC),
      )
      ..restore();
  }

  void _wear(Canvas c, double t) {
    switch (s.widget.outfit) {
      case ShopItem.outfitScarf:
        const red = Color(0xFFD5694E), dark = Color(0xFFB04F38);
        c
          ..drawPath(
            Path()
              ..moveTo(-24, -34)
              ..quadraticBezierTo(-33, -14 + 2 * math.sin(t * 1.6), -27, -4)
              ..lineTo(-16, -7)
              ..quadraticBezierTo(-19, -20, -14, -34)
              ..close(),
            fillOf(dark),
          )
          ..drawPath(
            Path()
              ..moveTo(-28, -38)
              ..quadraticBezierTo(2, -27, 28, -38),
            lineOf(red, 9),
          );
      case ShopItem.outfitRainHat:
        const y = Color(0xFFF3C24B);
        c
          ..drawPath(
            Path()
              ..moveTo(-24, -72)
              ..cubicTo(-22, -100, 22, -102, 27, -76)
              ..close(),
            fillOf(y),
          )
          ..drawPath(
            Path()
              ..moveTo(-44, -60)
              ..quadraticBezierTo(-26, -76, 4, -76)
              ..quadraticBezierTo(28, -78, 36, -70)
              ..quadraticBezierTo(8, -72, -10, -66)
              ..quadraticBezierTo(-30, -60, -44, -60)
              ..close(),
            fillOf(const Color(0xFFDCA52F)),
          );
      case ShopItem.outfitCap:
        c
          ..drawPath(
            Path()
              ..moveTo(-27, -76)
              ..cubicTo(-34, -96, 30, -102, 29, -79)
              ..close(),
            fillOf(const Color(0xFFF8F1E1)),
          )
          ..drawPath(
            poly([-26, -80, 28, -82, 28, -74, -25, -71]),
            fillOf(const Color(0xFF22384A)),
          )
          ..drawPath(
            Path()
              ..moveTo(4, -73)
              ..quadraticBezierTo(26, -76, 38, -69)
              ..quadraticBezierTo(22, -67, 6, -69)
              ..close(),
            fillOf(const Color(0xFF13222C)),
          )
          ..drawCircle(
            const Offset(10, -78),
            3.2,
            fillOf(const Color(0xFFF2C14E)),
          );
      case ShopItem.outfitFlower:
        const at = Offset(-13, -78);
        for (var i = 0; i < 5; i++) {
          final a = i * math.pi * 2 / 5;
          c.drawCircle(
            at + Offset(math.cos(a), math.sin(a)) * 6,
            5,
            fillOf(const Color(0xFFF3B4C4)),
          );
        }
        c.drawCircle(at, 3.8, fillOf(const Color(0xFFF2C14E)));
      default:
        break;
    }
  }

  void _dream(Canvas c, double t) {
    for (var i = 0; i < 2; i++) {
      final k = (t * .28 + i * .5) % 1.0;
      final x = 28 + k * 12, y = -80 - k * 20, z = 4 + k * 3;
      c.drawPath(
        poly([x, y, x + z, y, x, y + z, x + z, y + z], close: false),
        lineOf(
          const Color(0xFF8FA6C4).withValues(alpha: math.sin(k * math.pi)),
          2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_GalePainter old) => true;
}
