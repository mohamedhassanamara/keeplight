import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/draw.dart';
import '../../core/motion.dart';
import '../../domain/game.dart' show ShopItem;
import '../../domain/milestones.dart';
import '../coast/lighthouse.dart';

/// Paints the place of a milestone in a box about 120 wide and 110 high,
/// standing on y = 0. [lit] 0..1: from a shape in the mist to full colour.
void drawPlace(Canvas c, Milestone m, double t, double lit, Color mist) {
  Color k(int argb) => mix(mist, Color(argb), .16 + .84 * lit);
  void lamp(Offset at, [double r = 5]) {
    if (lit > .02) {
      (Glows()..add(
            at,
            r * (5 + .4 * math.sin(t * 2 + at.dx)),
            const Color(0xFFFFC55C).withValues(alpha: .5 * lit),
          ))
          .paint(c);
    }
    c.drawCircle(at, r, fillOf(k(0xFFFFE2A0)));
  }

  void ground(double w, [int color = 0xFF4E7A62]) => c.drawOval(
    Rect.fromCenter(center: const Offset(0, 2), width: w, height: 18),
    fillOf(k(color)),
  );

  final wood = k(0xFF9A7552), dark = k(0xFF5E4634);
  final stone = k(0xFFB9B7A8), shade = k(0xFF8F8E82);
  switch (m) {
    case Milestone.m20: // three balanced stones, and a pulse in the water
      ground(104);
      c
        ..drawOval(const Rect.fromLTRB(-30, -22, 30, 4), fillOf(stone))
        ..drawOval(const Rect.fromLTRB(-20, -42, 22, -20), fillOf(shade))
        ..drawOval(const Rect.fromLTRB(-13, -57, 13, -40), fillOf(stone));
      lamp(const Offset(0, -64), 5.5);
      final p = Path()..moveTo(-50, 14);
      for (final (x, y) in const [
        (-26.0, 0.0),
        (-20.0, -9.0),
        (-13.0, 8.0),
        (-7.0, 0.0),
        (50.0, 0.0),
      ]) {
        p.lineTo(x, 14 + y * (.8 + .2 * math.sin(t * 2.4)));
      }
      c.drawPath(p, lineOf(k(0xFF8CC8EA), 2.6));
    case Milestone.h8: // a rock pool with bubbles
      c
        ..drawPath(
          smooth([-54, 4, -50, -16, -28, -24, 0, -20, 30, -26, 52, -12, 54, 4]),
          fillOf(k(0xFF7C8B87)),
        )
        ..drawOval(const Rect.fromLTRB(-40, -18, 40, 6), fillOf(k(0xFF4FA5B0)))
        ..drawOval(
          const Rect.fromLTRB(-31, -15, 20, -4),
          fillOf(k(0xFF7CC5C8)),
        );
      for (var i = 0; i < 6; i++) {
        final u = (t * .22 + i / 6) % 1.0;
        c.drawCircle(
          Offset(-26 + i * 11 + 3 * math.sin(t + i * 2), -10 - 52 * u),
          2.5 + (i % 3) * 1.6,
          lineOf(k(0xFFD9F1F0).withValues(alpha: math.sin(u * math.pi)), 1.7),
        );
      }
      for (var i = 0; i < 5; i++) {
        c.drawPath(
          Path()
            ..moveTo(38, 2)
            ..quadraticBezierTo(
              30 + i * 5,
              -14,
              26 + i * 6.5,
              -20 + (i - 2).abs() * 3,
            ),
          lineOf(k(0xFFF3A78F), 3.6),
        );
      }
    case Milestone.h48: // herbs in clay pots
      ground(110);
      for (final (x, h, leaf, flower) in const [
        (-30.0, 34.0, 0xFF7FA06B, 0xFFE59AB4),
        (4.0, 46.0, 0xFF6F9A72, 0xFFF2C14E),
        (35.0, 30.0, 0xFF9BB56E, 0xFFC7A7E0),
      ]) {
        for (var i = -2; i <= 2; i++) {
          final tip = Offset(
            x + i * 7.5 + 2 * math.sin(t * 1.1 + i + x),
            -22 - h + i.abs() * 7,
          );
          c.drawPath(
            Path()
              ..moveTo(x, -20)
              ..quadraticBezierTo(x + i * 2, -30, tip.dx, tip.dy),
            lineOf(k(leaf), 3),
          );
          for (var j = 1; j < 4; j++) {
            final at = Offset.lerp(Offset(x, -20), tip, j / 4)!;
            c.drawOval(
              Rect.fromCenter(
                center: at + Offset(i.isEven ? 4 : -4, 0),
                width: 8,
                height: 4.4,
              ),
              fillOf(k(leaf)),
            );
          }
          if (i.isEven) c.drawCircle(tip, 4, fillOf(k(flower)));
        }
        c
          ..drawPath(
            poly([x - 14, -20, x + 14, -20, x + 10, 3, x - 10, 3]),
            fillOf(k(0xFFC4704F)),
          )
          ..drawRRect(
            RRect.fromLTRBR(x - 16, -25, x + 16, -18, const Radius.circular(2)),
            fillOf(k(0xFFDB8A67)),
          );
      }
    case Milestone.h72: // the gate stands open
      ground(116);
      for (final x in const [-46.0, 34.0]) {
        c
          ..drawRRect(
            RRect.fromLTRBR(x, -56, x + 10, 3, const Radius.circular(3)),
            fillOf(dark),
          )
          ..drawCircle(Offset(x + 5, -58), 6, fillOf(dark));
      }
      final open = 14 + 3 * math.sin(t * .8);
      for (var i = 0; i < 4; i++) {
        final f = i / 3;
        final x = lerp(-34, 4 - open * .2, f), dy = open * f * .7;
        c.drawRRect(
          RRect.fromLTRBR(
            x,
            -46 + dy,
            x + 7,
            -2 + dy,
            const Radius.circular(2),
          ),
          fillOf(wood),
        );
      }
      c
        ..drawLine(
          const Offset(-36, -36),
          Offset(8, -36 + open * .7),
          lineOf(wood, 5),
        )
        ..drawLine(
          const Offset(-36, -14),
          Offset(8, -14 + open * .7),
          lineOf(wood, 5),
        );
      for (var i = 0; i < 3; i++) {
        final u = (t * .2 + i / 3) % 1.0, y = -66.0 - i * 13;
        c.drawPath(
          Path()
            ..moveTo(-46 + 60 * u, y)
            ..relativeCubicTo(12, -9, 20, 8, 34, 0),
          lineOf(
            k(0xFFD9ECEB).withValues(alpha: .8 * math.sin(u * math.pi)),
            2.8,
          ),
        );
      }
      lamp(const Offset(39, -70), 4.6);
    case Milestone.w2: // steps up the cliff
      c.drawPath(
        smooth([
          -56,
          4,
          -20,
          4,
          20,
          -30,
          30,
          -66,
          54,
          -70,
          58,
          -30,
          58,
          4,
        ], close: true),
        fillOf(k(0xFF5C7F69)),
      );
      for (var i = 0; i < 7; i++) {
        final x = -44.0 + i * 13, y = -i * 10.6;
        c
          ..drawRect(Rect.fromLTRB(x, y - 5, x + 24, y + 5), fillOf(shade))
          ..drawRect(Rect.fromLTRB(x, y - 8, x + 24, y - 3), fillOf(stone));
      }
      c.drawLine(
        const Offset(-42, -30),
        const Offset(42, -98),
        lineOf(dark, 3),
      );
      for (var i = 0; i < 4; i++) {
        c.drawLine(
          Offset(-42 + i * 28, -30 - i * 22.7),
          Offset(-42 + i * 28, -4 - i * 21.0),
          lineOf(dark, 3),
        );
      }
      lamp(const Offset(46, -92), 5);
    case Milestone.mo1: // a pier and a sleeping boat
      for (var i = 0; i < 3; i++) {
        c.drawLine(
          Offset(-54 + i * 6, 8 + i * 5 + math.sin(t + i)),
          Offset(54 - i * 8, 8 + i * 5 + math.sin(t + i + 1)),
          lineOf(k(0xFF6FB3BF), 2.2),
        );
      }
      for (final x in const [-46.0, -22.0, 2.0]) {
        c.drawRect(Rect.fromLTWH(x, -20, 5, 28), fillOf(dark));
      }
      c.drawRRect(
        RRect.fromLTRBR(-56, -26, 16, -18, const Radius.circular(2)),
        fillOf(wood),
      );
      c
        ..save()
        ..translate(38, 4 + 1.6 * math.sin(t * 1.1))
        ..rotate(.04 * math.sin(t * .9))
        ..drawPath(
          Path()
            ..moveTo(-22, -14)
            ..lineTo(24, -14)
            ..quadraticBezierTo(20, 2, 10, 3)
            ..lineTo(-12, 3)
            ..quadraticBezierTo(-20, 0, -22, -14),
          fillOf(k(0xFFD5694E)),
        )
        ..drawRect(const Rect.fromLTWH(-22, -15, 46, 4), fillOf(k(0xFFF0E4CC)))
        ..restore()
        ..drawPath(
          Path()
            ..moveTo(12, -24)
            ..quadraticBezierTo(16, -4, 18, -8),
          lineOf(k(0xFFE8DCC0), 1.8),
        )
        ..drawLine(
          const Offset(-40, -26),
          const Offset(-40, -62),
          lineOf(dark, 3.6),
        );
      lamp(const Offset(-40, -66), 5.6);
    case Milestone.w12: // a bench and a telescope above the bay
      c.drawPath(
        smooth([
          -60,
          5,
          -46,
          -14,
          -10,
          -26,
          26,
          -26,
          50,
          -10,
          60,
          5,
        ], close: true),
        fillOf(k(0xFF4E7A62)),
      );
      c
        ..drawRRect(
          RRect.fromLTRBR(-34, -42, 2, -37, const Radius.circular(2)),
          fillOf(wood),
        )
        ..drawRRect(
          RRect.fromLTRBR(-36, -58, -31, -38, const Radius.circular(2)),
          fillOf(wood),
        )
        ..drawLine(
          const Offset(-29, -38),
          const Offset(-31, -22),
          lineOf(dark, 3.4),
        )
        ..drawLine(
          const Offset(-3, -38),
          const Offset(-1, -24),
          lineOf(dark, 3.4),
        );
      for (final x in const [18.0, 26.0, 34.0]) {
        c.drawLine(const Offset(26, -54), Offset(x, -22), lineOf(dark, 2.8));
      }
      c
        ..save()
        ..translate(26, -57)
        ..rotate(-.28 + .05 * math.sin(t * .5))
        ..drawRRect(
          RRect.fromLTRBR(-16, -5, 18, 5, const Radius.circular(3)),
          fillOf(k(0xFF4F7F8C)),
        )
        ..drawRRect(
          RRect.fromLTRBR(17, -7, 27, 7, const Radius.circular(3)),
          fillOf(k(0xFFE5B65C)),
        )
        ..restore();
    case Milestone.mo9: // the sail loft
      ground(116);
      c
        ..drawRect(const Rect.fromLTRB(-46, -44, 8, 3), fillOf(k(0xFFB9674A)))
        ..drawPath(poly([-52, -42, -19, -72, 14, -42]), fillOf(k(0xFF3F4B50)))
        ..drawRRect(
          RRect.fromLTRBR(-30, -26, -10, 3, const Radius.circular(2)),
          fillOf(dark),
        );
      lamp(const Offset(-20, -36), 4.4);
      c.drawLine(const Offset(38, 3), const Offset(38, -92), lineOf(dark, 4));
      final b = 7 * math.sin(t * 1.2);
      c
        ..drawPath(
          Path()
            ..moveTo(36, -88)
            ..quadraticBezierTo(10 + b, -52, 16, -14)
            ..quadraticBezierTo(28, -10, 36, -14)
            ..close(),
          fillOf(k(0xFFF7F1E3)),
        )
        ..drawPath(
          Path()
            ..moveTo(40, -80)
            ..quadraticBezierTo(62 + b, -50, 60, -18)
            ..quadraticBezierTo(50, -14, 40, -16)
            ..close(),
          fillOf(k(0xFFF0A35E)),
        );
    case Milestone.y1: // the bridge with its lamps lit
      c
        ..drawPath(
          Path()
            ..moveTo(-60, 4)
            ..lineTo(-60, -20)
            ..quadraticBezierTo(0, -58, 60, -20)
            ..lineTo(60, 4)
            ..lineTo(36, 4)
            ..quadraticBezierTo(0, -50, -36, 4)
            ..close(),
          fillOf(stone),
        )
        ..drawPath(
          Path()
            ..moveTo(-60, -24)
            ..quadraticBezierTo(0, -62, 60, -24),
          lineOf(shade, 5),
        );
      for (final (x, y) in const [
        (-44.0, -36.0),
        (-15.0, -46.0),
        (15.0, -46.0),
        (44.0, -36.0),
      ]) {
        c.drawLine(Offset(x, y), Offset(x, y - 20), lineOf(dark, 2.8));
        lamp(Offset(x, y - 23), 4.4);
      }
      for (var i = 0; i < 3; i++) {
        c.drawLine(
          Offset(-26 + i * 5 + 2 * math.sin(t + i), 4 + i * 4),
          Offset(26 - i * 5, 4 + i * 4),
          lineOf(k(0xFF6FB3BF), 2.2),
        );
      }
    case Milestone.y5: // the map house and its compass
      ground(116);
      c
        ..drawPath(
          poly([-40, 3, -40, -42, 40, -42, 40, 3]),
          fillOf(k(0xFFE8DEC6)),
        )
        ..drawPath(
          Path()
            ..moveTo(-46, -40)
            ..quadraticBezierTo(0, -104, 46, -40)
            ..close(),
          fillOf(k(0xFF4F7F8C)),
        )
        ..drawCircle(const Offset(0, -20), 17, fillOf(k(0xFFF8F1E1)))
        ..drawCircle(const Offset(0, -20), 17, lineOf(dark, 2.6))
        ..save()
        ..translate(0, -20)
        ..rotate(.5 + .12 * math.sin(t * .7))
        ..drawPath(poly([-4, 0, 0, -14, 4, 0]), fillOf(k(0xFFD5694E)))
        ..drawPath(poly([-4, 0, 0, 14, 4, 0]), fillOf(k(0xFF34596A)))
        ..restore()
        ..drawLine(
          const Offset(0, -72),
          const Offset(0, -88),
          lineOf(dark, 2.6),
        );
      lamp(const Offset(0, -92), 4.6);
    case Milestone.y10: // deep, clear water
      c
        ..drawPath(
          Path()
            ..moveTo(-58, -34)
            ..quadraticBezierTo(0, -26, 58, -34)
            ..quadraticBezierTo(52, 8, 0, 10)
            ..quadraticBezierTo(-52, 8, -58, -34),
          fillOf(k(0xFF3F9AA6)),
        )
        ..drawPath(
          Path()
            ..moveTo(-58, -34)
            ..quadraticBezierTo(-60, -56, -44, -58)
            ..quadraticBezierTo(-36, -40, -30, -31)
            ..close(),
          fillOf(k(0xFF7C8B87)),
        )
        ..drawPath(
          Path()
            ..moveTo(58, -34)
            ..quadraticBezierTo(58, -70, 40, -68)
            ..quadraticBezierTo(30, -48, 28, -31)
            ..close(),
          fillOf(k(0xFF8F9C95)),
        );
      for (final (y, speed, s, color) in const [
        (-19.0, .11, 1.0, 0xFFFFD27A),
        (-9.0, .08, 1.25, 0xFFF3A78F),
        (-1.0, .13, .8, 0xFFF7F1E3),
      ]) {
        final u = (t * speed + s) % 1.0;
        c
          ..save()
          ..translate(-38 + 76 * u, y + 1.4 * math.sin(t * 3 + s))
          ..scale(s)
          ..drawOval(
            const Rect.fromLTRB(-7, -3.4, 7, 3.4),
            fillOf(
              k(color).withValues(alpha: ramp(u, 0, .15) * ramp(1 - u, 0, .15)),
            ),
          )
          ..drawPath(
            poly([-6, 0, -12, -4, -12, 4]),
            fillOf(
              k(color).withValues(alpha: ramp(u, 0, .15) * ramp(1 - u, 0, .15)),
            ),
          )
          ..restore();
      }
    case Milestone.y15: // another light, further on
      ground(112);
      c
        ..save()
        ..scale(.62);
      if (lit < 1) {
        c.saveLayer(
          const Rect.fromLTRB(-60, -190, 60, 20),
          Paint()
            ..colorFilter = ColorFilter.mode(
              mist.withValues(alpha: .84 * (1 - lit)),
              BlendMode.srcATop,
            ),
        );
      }
      drawLighthouse(c, Offset.zero, ShopItem.houseStriped, 0, on: lit > .5);
      if (lit < 1) c.restore();
      c.restore();
      if (lit > .02) {
        final a = .32 * lit;
        c.drawPath(
          poly([0, -83, -80, -108, -80, -66]),
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(0, -83),
              const Offset(-80, -86),
              [
                const Color(0xFFFFE2A6).withValues(alpha: a),
                const Color(0x00FFE2A6),
              ],
            ),
        );
        lamp(const Offset(0, -81), 3);
      }
  }
}

/// One place on its own.
class PlaceArt extends StatefulWidget {
  const PlaceArt(this.milestone, {super.key, this.size = 200, this.lit = 1});
  final Milestone milestone;
  final double size;
  final double lit;
  @override
  State<PlaceArt> createState() => _PlaceArtState();
}

class _PlaceArtState extends State<PlaceArt>
    with SingleTickerProviderStateMixin {
  late final _clock = SceneClock(this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.run(
      !Motion.reduced(context) && TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.size, widget.size * .86),
        painter: _PlacePainter(
          _clock,
          widget.milestone,
          widget.lit,
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2C4454)
              : const Color(0xFFB4C6CC),
        ),
      ),
    ),
  );
}

class _PlacePainter extends CustomPainter {
  _PlacePainter(this.clock, this.m, this.lit, this.mist)
    : super(repaint: clock);
  final SceneClock clock;
  final Milestone m;
  final double lit;
  final Color mist;
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 130;
    c
      ..translate(s.width / 2, s.height - 20 * k)
      ..scale(k);
    drawPlace(c, m, clock.time, lit, mist);
  }

  @override
  bool shouldRepaint(_PlacePainter old) =>
      old.m != m || old.lit != lit || old.mist != mist;
}
