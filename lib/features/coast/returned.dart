import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/draw.dart';
import '../../domain/game.dart';
import 'sky.dart';

/// Where something lives on the coast: its foot, its size, and if it is out
/// on the water (drawn before the headland).
class ReturnedPlace {
  const ReturnedPlace(this.at, this.size, {this.sea = false});
  final Offset at;
  final double size;
  final bool sea;
}

const returnedPlaces = <Returned, ReturnedPlace>{
  Returned.grass: ReturnedPlace(Offset(258, -31), 20),
  Returned.crab: ReturnedPlace(Offset(214, 104), 17),
  Returned.gulls: ReturnedPlace(Offset(150, -120), 58, sea: true),
  Returned.thrift: ReturnedPlace(Offset(334, -30), 20),
  Returned.dinghy: ReturnedPlace(Offset(186, 66), 34, sea: true),
  Returned.starfish: ReturnedPlace(Offset(128, 122), 13),
  Returned.poppies: ReturnedPlace(Offset(278, 2), 24),
  Returned.heron: ReturnedPlace(Offset(238, 92), 40),
  Returned.seal: ReturnedPlace(Offset(150, 96), 36, sea: true),
  Returned.sailboat: ReturnedPlace(Offset(96, 14), 40, sea: true),
  Returned.pine: ReturnedPlace(Offset(350, -28), 62),
  Returned.turtle: ReturnedPlace(Offset(72, 142), 24),
  Returned.dolphins: ReturnedPlace(Offset(150, 34), 42, sea: true),
  Returned.trawler: ReturnedPlace(Offset(24, 24), 44, sea: true),
  Returned.whale: ReturnedPlace(Offset(56, 58), 62, sea: true),
  Returned.tallShip: ReturnedPlace(Offset(182, 6), 44, sea: true),
};

/// Colours of living things in the light of the moment.
class ReturnedInk {
  const ReturnedInk(this.dim);
  static ReturnedInk of(SkyInk sky) => ReturnedInk(sky.night * .42);

  /// In a page of the interface: full colour.
  static const page = ReturnedInk(0);
  final double dim;

  Color call(int argb) => mix(Color(argb), const Color(0xFF0E2433), dim);
}

/// Draws [r] standing on y = 0, about 100 units wide, centred on x = 0.
void drawReturned(Canvas c, Returned r, double t, ReturnedInk k) {
  switch (r) {
    case Returned.grass:
      _grass(c, t, k);
    case Returned.crab:
      _crab(c, t, k);
    case Returned.gulls:
      _gulls(c, t, k);
    case Returned.thrift:
      _thrift(c, t, k);
    case Returned.dinghy:
      _dinghy(c, t, k);
    case Returned.starfish:
      _starfish(c, k);
    case Returned.poppies:
      _poppies(c, t, k);
    case Returned.heron:
      _heron(c, t, k);
    case Returned.seal:
      _seal(c, t, k);
    case Returned.sailboat:
      _sailboat(c, t, k);
    case Returned.pine:
      _pine(c, t, k);
    case Returned.turtle:
      _turtle(c, t, k);
    case Returned.dolphins:
      _dolphins(c, t, k);
    case Returned.trawler:
      _trawler(c, t, k);
    case Returned.whale:
      _whale(c, t, k);
    case Returned.tallShip:
      _tallShip(c, t, k);
  }
}

void _grass(Canvas c, double t, ReturnedInk k) {
  for (var i = 0; i < 13; i++) {
    final x = -42.0 + i * 7;
    final h = 34 + 44 * noise(i, 3);
    final lean = (noise(i, 4) - .5) * 26 + 7 * math.sin(t * 1.1 + i * .5);
    c.drawPath(
      Path()
        ..moveTo(x - 2.6, 2)
        ..quadraticBezierTo(x + lean * .2, -h * .6, x + lean, -h)
        ..quadraticBezierTo(x + lean * .3 + 3, -h * .5, x + 3, 2)
        ..close(),
      fillOf(k(i.isEven ? 0xFF7FA06B : 0xFFA5B878)),
    );
  }
}

void _crab(Canvas c, double t, ReturnedInk k) {
  final shell = fillOf(k(0xFFD97B5B)), dark = k(0xFFA9533B);
  final step = math.sin(t * 2.2) * (math.sin(t * .37) > .3 ? 1 : 0);
  c
    ..save()
    ..translate(step * 5, 0);
  for (final s in const [-1.0, 1.0]) {
    for (var i = 0; i < 3; i++) {
      final lift = 3 * math.sin(t * 9 + i * 2) * step.abs();
      c.drawPath(
        poly([
          s * 20,
          -20,
          s * (33 + i * 4),
          -25 + i * 7.0 + lift,
          s * (38 + i * 3),
          -4 + lift,
        ], close: false),
        lineOf(dark, 4),
      );
    }
    c.drawPath(poly([s * 22, -28, s * 36, -42], close: false), lineOf(dark, 6));
    final snap = .3 + .25 * math.max(0, math.sin(t * 1.3 + s));
    c.drawArc(
      Rect.fromCenter(center: Offset(s * 38, -52), width: 25, height: 25),
      -math.pi / 2 + snap,
      math.pi * 2 - snap * 2,
      true,
      shell,
    );
    c
      ..drawLine(Offset(s * 8, -38), Offset(s * 9, -50), lineOf(dark, 3))
      ..drawCircle(Offset(s * 9, -52), 4.4, fillOf(k(0xFF1A2A33)));
  }
  c
    ..drawOval(const Rect.fromLTRB(-29, -43, 29, -8), shell)
    ..drawArc(
      const Rect.fromLTRB(-11, -32, 11, -17),
      .3,
      math.pi - .6,
      false,
      lineOf(dark, 3),
    )
    ..restore();
}

void _gulls(Canvas c, double t, ReturnedInk k) {
  for (var i = 0; i < 4; i++) {
    final a = t * .13 + i * 1.7;
    final at = Offset(76 * math.sin(a), 26 * math.sin(a * 2 + i) - i * 12);
    final flap =
        math.sin(t * 3.4 + i * 2) * ramp(math.sin(t * .5 + i), -.2, .5);
    final s = 13.0 - i * 1.4;
    c.drawPath(
      Path()
        ..moveTo(at.dx - s, at.dy - 3 - flap * 6)
        ..quadraticBezierTo(at.dx - s * .4, at.dy - 6 + flap * 2, at.dx, at.dy)
        ..quadraticBezierTo(
          at.dx + s * .4,
          at.dy - 6 + flap * 2,
          at.dx + s,
          at.dy - 3 - flap * 6,
        ),
      lineOf(k(0xFFF5F2E9), 3),
    );
  }
}

void _thrift(Canvas c, double t, ReturnedInk k) {
  c.drawOval(const Rect.fromLTRB(-40, -18, 40, 6), fillOf(k(0xFF6F8F62)));
  for (var i = 0; i < 8; i++) {
    final x = -32.0 + i * 9.2;
    final h = 34 + 24 * noise(i, 8);
    final top = Offset(x + 4 * math.sin(t * 1.2 + i), -h);
    c
      ..drawLine(Offset(x, -8), top, lineOf(k(0xFF6F8F62), 2.4))
      ..drawCircle(top, 7.6, fillOf(k(0xFFE59AB4)))
      ..drawCircle(top - const Offset(2, 2.4), 3.4, fillOf(k(0xFFF6C6D5)));
  }
}

void _poppies(Canvas c, double t, ReturnedInk k) {
  for (var i = 0; i < 6; i++) {
    final x = -38.0 + i * 15;
    final h = 40 + 34 * noise(i, 18);
    final top = Offset(x + 6 * math.sin(t * .9 + i * 1.4), -h);
    c
      ..drawPath(
        Path()
          ..moveTo(x, 3)
          ..quadraticBezierTo(x - 3, -h * .5, top.dx, top.dy),
        lineOf(k(0xFF7E9C63), 2.8),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(x + 6, -h * .32), width: 14, height: 5),
        fillOf(k(0xFF7E9C63)),
      );
    final petal = fillOf(k(i.isEven ? 0xFFEE8A5E : 0xFFF2B14F));
    for (var p = 0; p < 4; p++) {
      final a = p * math.pi / 2 + .6 + i;
      c.drawOval(
        Rect.fromCenter(
          center: top + Offset(math.cos(a), math.sin(a) * .7) * 6,
          width: 15,
          height: 12,
        ),
        petal,
      );
    }
    c.drawCircle(top, 3.6, fillOf(k(0xFF4A3524)));
  }
}

void _starfish(Canvas c, ReturnedInk k) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5 + .2;
    final r = i.isEven ? 44.0 : 17.0;
    final o = Offset(math.cos(a) * r, -30 + math.sin(a) * r * .72);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  p.close();
  c
    ..drawPath(p, lineOf(k(0xFFF0A35E), 14))
    ..drawPath(p, fillOf(k(0xFFF0A35E)));
  for (var i = 0; i < 5; i++) {
    final a = -math.pi / 2 + i * 2 * math.pi / 5 + .2;
    for (final r in const [12.0, 26.0]) {
      c.drawCircle(
        Offset(math.cos(a) * r, -30 + math.sin(a) * r * .72),
        3.2,
        fillOf(k(0xFFFBD9A6)),
      );
    }
  }
}

void _dinghy(Canvas c, double t, ReturnedInk k) {
  c
    ..save()
    ..translate(0, 2 * math.sin(t * 1.1))
    ..rotate(.045 * math.sin(t * .9))
    ..drawPath(
      Path()
        ..moveTo(-48, -24)
        ..lineTo(50, -27)
        ..quadraticBezierTo(44, -4, 26, 2)
        ..lineTo(-32, 2)
        ..quadraticBezierTo(-45, -6, -48, -24)
        ..close(),
      fillOf(k(0xFFC46F4E)),
    )
    ..drawPath(
      poly([-48, -24, 50, -27, 47, -18, -46, -15]),
      fillOf(k(0xFFF0E4CC)),
    )
    ..drawLine(
      const Offset(-18, -26),
      const Offset(26, -40),
      lineOf(k(0xFFB99B6D), 3.4),
    )
    ..restore();
}

void _heron(Canvas c, double t, ReturnedInk k) {
  final grey = fillOf(k(0xFF9DB2BD)), dark = k(0xFF4B6573);
  final dip = ramp(math.sin(t * .33), .82, .97);
  c
    ..drawLine(const Offset(-5, 0), const Offset(-4, -36), lineOf(dark, 2.4))
    ..drawLine(const Offset(6, 0), const Offset(3, -36), lineOf(dark, 2.4))
    ..drawPath(
      Path()
        ..moveTo(-34, -34)
        ..quadraticBezierTo(-14, -62, 12, -56)
        ..quadraticBezierTo(22, -48, 12, -38)
        ..quadraticBezierTo(-8, -28, -34, -34)
        ..close(),
      grey,
    )
    ..drawPath(
      Path()
        ..moveTo(-34, -34)
        ..quadraticBezierTo(-12, -50, 8, -46)
        ..quadraticBezierTo(-8, -30, -34, -34)
        ..close(),
      fillOf(dark),
    );
  final head = Offset(lerp(20, 36, dip), lerp(-88, -48, dip));
  c
    ..drawPath(
      Path()
        ..moveTo(12, -52)
        ..cubicTo(32, -62, 2, -76, head.dx, head.dy),
      lineOf(k(0xFFC7D5DB), 6.4),
    )
    ..drawCircle(head, 6, fillOf(k(0xFFDDE7EA)))
    ..drawPath(
      poly([
        head.dx + 3,
        head.dy - 3,
        head.dx + 26,
        head.dy + 3 + dip * 8,
        head.dx + 3,
        head.dy + 3,
      ]),
      fillOf(k(0xFFE5A94E)),
    )
    ..drawLine(
      head + const Offset(-1, -4),
      head + const Offset(-15, -5),
      lineOf(dark, 2.6),
    )
    ..drawCircle(head + const Offset(2, -1), 1.3, fillOf(k(0xFF14232C)));
}

void _seal(Canvas c, double t, ReturnedInk k) {
  final rock = k(0xFF4A5B61), fur = k(0xFF8E9BA0);
  final nod = 2.4 * math.sin(t * .8);
  c
    ..drawPath(
      Path()
        ..moveTo(-52, 8)
        ..quadraticBezierTo(-40, -14, -8, -13)
        ..quadraticBezierTo(38, -17, 52, 8)
        ..close(),
      fillOf(rock),
    )
    ..drawPath(
      Path()
        ..moveTo(-46, -26)
        ..quadraticBezierTo(-38, -16, -28, -16)
        ..quadraticBezierTo(2, -10, 24, -14)
        ..quadraticBezierTo(38, -32, 32, -50 + nod)
        ..quadraticBezierTo(24, -62 + nod, 13, -52 + nod)
        ..quadraticBezierTo(8, -40, -10, -34)
        ..quadraticBezierTo(-30, -28, -46, -26)
        ..close(),
      fillOf(fur),
    )
    ..drawPath(
      poly([-44, -25, -56, -37, -52, -22, -57, -14, -42, -18]),
      fillOf(fur),
    )
    ..drawPath(
      Path()
        ..moveTo(10, -20)
        ..quadraticBezierTo(4, -8, -8, -8)
        ..quadraticBezierTo(4, -18, 10, -20),
      fillOf(mix(fur, rock, .5)),
    )
    ..drawCircle(Offset(27, -50 + nod), 2.2, fillOf(k(0xFF14232C)))
    ..drawCircle(Offset(35, -45 + nod), 2.4, fillOf(k(0xFF14232C)));
}

void _sail(Canvas c, List<double> xy, Color color) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 4) {
    p.quadraticBezierTo(xy[i], xy[i + 1], xy[i + 2], xy[i + 3]);
  }
  c.drawPath(p..close(), fillOf(color));
}

void _sailboat(Canvas c, double t, ReturnedInk k) {
  c
    ..save()
    ..translate(8 * math.sin(t * .07), 1.6 * math.sin(t))
    ..rotate(.04 * math.sin(t * .7))
    ..drawLine(
      const Offset(0, -8),
      const Offset(0, -98),
      lineOf(k(0xFF6B5A45), 3),
    );
  _sail(c, [4, -94, 38, -50, 42, -18, 22, -15, 4, -18], k(0xFFF7F1E3));
  _sail(c, [-4, -84, -22, -50, -34, -18, -18, -16, -4, -18], k(0xFFF0A35E));
  c
    ..drawPath(poly([-40, -11, 46, -11, 34, 5, -28, 5]), fillOf(k(0xFF34596A)))
    ..drawLine(
      const Offset(-38, -11),
      const Offset(44, -11),
      lineOf(k(0xFFF7F1E3), 2.4),
    )
    ..restore();
}

void _pine(Canvas c, double t, ReturnedInk k) {
  final sway = 2 * math.sin(t * .6);
  c.drawPath(
    Path()
      ..moveTo(-4, 4)
      ..quadraticBezierTo(-1, -44, -10, -80)
      ..lineTo(-4, -82)
      ..quadraticBezierTo(8, -44, 6, 4)
      ..close(),
    fillOf(k(0xFF6A5544)),
  );
  // Bent by the wind from the sea.
  for (final (x, y, w, h, tone) in const [
    (4.0, -42.0, 54.0, 20.0, 0xFF3E6B57),
    (-2.0, -62.0, 78.0, 25.0, 0xFF4B7D64),
    (8.0, -84.0, 62.0, 24.0, 0xFF5C9075),
  ]) {
    c.drawOval(
      Rect.fromCenter(
        center: Offset(x + 8 + sway * (-y / 60), y),
        width: w,
        height: h,
      ),
      fillOf(k(tone)),
    );
  }
}

void _turtle(Canvas c, double t, ReturnedInk k) {
  final skin = fillOf(k(0xFF8BA876)), shell = k(0xFF5B7A55);
  final walk = math.sin(t * .8);
  c
    ..drawOval(Rect.fromLTWH(20 + walk * 3, -14, 24, 13), skin)
    ..drawOval(Rect.fromLTWH(-42 - walk * 3, -12, 22, 11), skin)
    ..drawOval(Rect.fromLTWH(32 + walk, -31, 21, 16), skin)
    ..drawCircle(Offset(46 + walk, -25), 1.9, fillOf(k(0xFF14232C)))
    ..drawPath(
      Path()
        ..moveTo(-36, -9)
        ..quadraticBezierTo(-28, -52, 2, -51)
        ..quadraticBezierTo(32, -48, 38, -9)
        ..close(),
      fillOf(shell),
    );
  final line = lineOf(k(0xFF82A070), 3);
  c
    ..drawPath(poly([-20, -10, -11, -34, 13, -34, 23, -10], close: false), line)
    ..drawLine(const Offset(-11, -34), const Offset(-18, -43), line)
    ..drawLine(const Offset(13, -34), const Offset(20, -42), line);
}

void _dolphins(Canvas c, double t, ReturnedInk k) {
  for (var i = 0; i < 2; i++) {
    final cycle = (t * .16 + i * .16) % 1;
    if (cycle > .42) continue;
    final u = cycle / .42;
    final x = lerp(-60, 50, u) + i * 22, y = 14 - 58 * math.sin(u * math.pi);
    c
      ..save()
      ..clipRect(const Rect.fromLTRB(-120, -130, 140, 0))
      ..translate(x, y)
      ..rotate(lerp(-.85, .95, u))
      ..scale(.62)
      ..drawPath(
        Path()
          ..moveTo(-40, 4)
          ..quadraticBezierTo(-12, -22, 24, -9)
          ..quadraticBezierTo(34, -5, 48, -2)
          ..quadraticBezierTo(34, 5, 22, 6)
          ..quadraticBezierTo(-8, 14, -40, 4)
          ..close(),
        fillOf(k(0xFF6E94A6)),
      )
      ..drawPath(
        poly([-38, 4, -58, -8, -52, 5, -56, 16]),
        fillOf(k(0xFF6E94A6)),
      )
      ..drawPath(poly([-6, -13, -14, -30, 8, -13]), fillOf(k(0xFF547A8D)))
      ..drawPath(
        Path()
          ..moveTo(36, 3)
          ..quadraticBezierTo(8, 9, -20, 7)
          ..quadraticBezierTo(8, 2, 36, 3),
        fillOf(k(0xFFD5E2E6)),
      )
      ..restore();
  }
}

void _trawler(Canvas c, double t, ReturnedInk k) {
  c
    ..save()
    ..translate(0, 1.5 * math.sin(t * .8 + 1))
    ..rotate(.022 * math.sin(t * .6))
    ..drawPath(
      Path()
        ..moveTo(-48, -22)
        ..lineTo(36, -20)
        ..quadraticBezierTo(46, -24, 54, -32)
        ..quadraticBezierTo(50, -4, 40, 5)
        ..lineTo(-42, 5)
        ..close(),
      fillOf(k(0xFF2F6472)),
    )
    ..drawRect(const Rect.fromLTWH(-44, -4, 88, 5), fillOf(k(0xFFC9614A)))
    ..drawRect(const Rect.fromLTWH(-6, -48, 28, 28), fillOf(k(0xFFF3ECDC)))
    ..drawRect(const Rect.fromLTWH(-10, -52, 36, 5), fillOf(k(0xFFC9614A)))
    ..drawRect(const Rect.fromLTWH(-1, -43, 8, 9), fillOf(k(0xFFFFD27A)))
    ..drawRect(const Rect.fromLTWH(10, -43, 8, 9), fillOf(k(0xFFFFD27A)))
    ..drawLine(
      const Offset(-24, -20),
      const Offset(-24, -76),
      lineOf(k(0xFF6B5A45), 3),
    )
    ..drawLine(
      const Offset(-24, -72),
      const Offset(-46, -34),
      lineOf(k(0xFF6B5A45), 2),
    )
    ..drawPath(
      poly([-24, -76, -24, -66, -12 + 2 * math.sin(t * 3), -71]),
      fillOf(k(0xFFF0A35E)),
    )
    ..restore();
}

void _whale(Canvas c, double t, ReturnedInk k) {
  final cycle = (t * .055) % 1;
  final up = ramp(cycle, .05, .2) * (1 - ramp(cycle, .55, .72));
  if (up < .01) return;
  c
    ..save()
    ..clipRect(const Rect.fromLTRB(-80, -140, 80, 0))
    ..translate(0, 34 * (1 - up))
    ..drawPath(
      Path()
        ..moveTo(-52, 6)
        ..quadraticBezierTo(-48, -31, -8, -32)
        ..quadraticBezierTo(24, -31, 48, 6)
        ..close(),
      fillOf(k(0xFF3F6478)),
    )
    ..drawPath(poly([18, -26, 26, -36, 30, -18]), fillOf(k(0xFF34566A)))
    ..drawCircle(const Offset(-34, -9), 2, fillOf(k(0xFF14232C)));
  final blow = ramp(cycle, .2, .26) * (1 - ramp(cycle, .32, .46));
  if (blow > .01) {
    final g = Glows();
    for (var i = 0; i < 9; i++) {
      final s = (i - 4) / 4;
      g.add(
        Offset(-14 + s * 20 * blow, -36 - (40 - 18 * s * s) * blow),
        9,
        const Color(0xFFE6F1F4).withValues(alpha: .5 * blow),
      );
    }
    g.paint(c);
  }
  c.restore();
}

void _tallShip(Canvas c, double t, ReturnedInk k) {
  c
    ..save()
    ..translate(6 * math.sin(t * .05), math.sin(t * .7));
  final mast = lineOf(k(0xFF6B5A45), 2.6);
  for (final x in const [-24.0, 4.0, 30.0]) {
    c.drawLine(Offset(x, -12), Offset(x, -102 + x.abs() * .4), mast);
  }
  for (final (x, top) in const [(-24.0, -88.0), (4.0, -98.0), (30.0, -86.0)]) {
    for (var i = 0; i < 3; i++) {
      final y = top + i * 25, w = 9.0 + i * 2.6;
      _sail(c, [
        x - w, y, //
        x, y - 3, x + w, y,
        x + w + 6, y + 11, x + w + 1, y + 21,
        x, y + 17, x - w - 1, y + 21,
        x - w + 5, y + 11, x - w, y,
      ], k(i == 1 ? 0xFFF1E6CF : 0xFFFBF6EA));
    }
  }
  c
    ..drawPath(
      Path()
        ..moveTo(-48, -20)
        ..lineTo(46, -14)
        ..lineTo(64, -24)
        ..quadraticBezierTo(50, 2, 38, 5)
        ..lineTo(-36, 5)
        ..quadraticBezierTo(-47, -4, -48, -20)
        ..close(),
      fillOf(k(0xFF5A4334)),
    )
    ..drawLine(
      const Offset(-46, -10),
      const Offset(46, -5),
      lineOf(k(0xFFE5B65C), 2.4),
    )
    ..restore();
}
