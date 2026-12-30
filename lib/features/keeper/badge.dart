import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/draw.dart';
import '../../core/motion.dart';
import '../../domain/game.dart';

/// The keeper's badge. Each rank adds a shape and a better material: from a
/// pebble with a spark to a gold star over a lit shore.
class RankBadge extends StatefulWidget {
  const RankBadge(
    this.rank, {
    super.key,
    this.size = 120,
    this.frame = ShopItem.frameNone,
    this.lit = true,
    this.shine,
  });
  final Rank rank;
  final double size;
  final ShopItem frame;
  final bool lit;

  /// 0..1 sweeps a light over it, for the moment it is earned.
  final Animation<double>? shine;
  @override
  State<RankBadge> createState() => _RankBadgeState();
}

class _RankBadgeState extends State<RankBadge>
    with SingleTickerProviderStateMixin {
  late final _clock = SceneClock(this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.run(
      widget.lit &&
          !Motion.reduced(context) &&
          TickerMode.valuesOf(context).enabled,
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
        size: Size.square(widget.size),
        painter: _BadgePainter(
          _clock,
          widget.rank,
          widget.frame,
          widget.lit,
          widget.shine,
          Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(
    this.clock,
    this.rank,
    this.frame,
    this.lit,
    this.shine,
    this.dark,
  ) : super(repaint: Listenable.merge([clock, shine]));
  final SceneClock clock;
  final Rank rank;
  final ShopItem frame;
  final bool lit, dark;
  final Animation<double>? shine;

  // Stone, driftwood, slate, copper, bronze, steel, silver, gold.
  static const _materials = [
    (Color(0xFFB7BDB8), Color(0xFF8C9692), Color(0xFF6B7672)),
    (Color(0xFFC79E6E), Color(0xFFA47A4C), Color(0xFF7C5833)),
    (Color(0xFF8FA9B5), Color(0xFF64808E), Color(0xFF465F6C)),
    (Color(0xFFEBA37E), Color(0xFFCB7450), Color(0xFF974F33)),
    (Color(0xFFDDB46E), Color(0xFFB3853D), Color(0xFF7F5B22)),
    (Color(0xFFC9DCE6), Color(0xFF8FAABA), Color(0xFF5F7E90)),
    (Color(0xFFF3F6F4), Color(0xFFC3CECF), Color(0xFF8D9DA1)),
    (Color(0xFFFFE08F), Color(0xFFF2B73F), Color(0xFFBB7E1B)),
  ];

  Path _outline(double r) {
    switch (rank) {
      case Rank.watcher: // a pebble
        return smooth([
          -r * .9, -r * .1, -r * .55, -r * .72, r * .1, -r * .82, //
          r * .8, -r * .45, r * .9, r * .2, r * .45, r * .76, //
          -r * .3, r * .8, -r * .82, r * .42,
        ], close: true);
      case Rank.lampHand:
        return Path()
          ..addOval(Rect.fromCircle(center: Offset.zero, radius: r * .88));
      default:
        // More points, sharper, with each rank.
        final points = const [0, 0, 6, 8, 8, 10, 12, 16][rank.index];
        final inner = const [0.0, 0, .9, .86, .78, .84, .8, .82][rank.index];
        final p = Path();
        for (var i = 0; i < points * 2; i++) {
          final a = -math.pi / 2 + i * math.pi / points;
          final k = i.isEven ? r : r * inner;
          final o = Offset(math.cos(a) * k, math.sin(a) * k);
          i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        return p..close();
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final t = clock.time;
    c
      ..translate(s.width / 2, s.height / 2)
      ..scale(s.width / 200);
    final grey = dark ? const Color(0xFF22384A) : const Color(0xFFC9D6DA);
    final (a, b, d) = _materials[rank.index];
    Color k(Color x) => lit ? x : mix(grey, x, .1);
    _frame(c, t);

    if (rank.index >= 5) {
      // Waves carry the highest ranks.
      for (final side in [-1.0, 1.0]) {
        for (var i = 0; i < 3; i++) {
          c.drawPath(
            Path()
              ..moveTo(side * 22, 74 + i * 7)
              ..quadraticBezierTo(
                side * (64 + i * 2),
                78 + i * 3,
                side * (76 - i * 2),
                40 + i * 14,
              ),
            lineOf(k(mix(b, d, i / 3)), 6),
          );
        }
      }
    }
    final body = _outline(72);
    final sweep = math.sin(t * .5);
    c
      ..save()
      ..translate(0, 4)
      ..drawPath(body, fillOf(k(d)))
      ..restore()
      ..drawPath(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment(-1 + .3 * sweep, -1),
            end: Alignment(1 + .3 * sweep, 1),
            colors: [k(a), k(b)],
          ).createShader(const Rect.fromLTRB(-72, -72, 72, 72)),
      );
    // The window: a small night sea with this rank's light in it.
    const r = 47.0;
    final disc = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    c
      ..drawCircle(Offset.zero, r + 4, fillOf(k(d)))
      ..save()
      ..clipPath(disc)
      ..drawCircle(
        Offset.zero,
        r,
        fillOf(
          lit
              ? const Color(0xFF16384C)
              : mix(grey, const Color(0xFF16384C), .15),
        ),
      );
    if (lit) {
      for (var i = 0; i < rank.index * 3; i++) {
        c.drawCircle(
          Offset(-r + 2 * r * noise(i, 41), -r + 52 * noise(i, 42)),
          .8 + noise(i, 43),
          fillOf(
            const Color(0xFFFFF3D0)
                .withValues(alpha: .4 + .4 * math.sin(t * 1.4 + i)),
          ),
        );
      }
      _light(c, t);
      c.drawPath(
        Path()
          ..moveTo(-r, 24 + 1.5 * math.sin(t))
          ..quadraticBezierTo(-20, 18, 0, 24)
          ..quadraticBezierTo(22, 30, r, 24)
          ..lineTo(r, r)
          ..lineTo(-r, r)
          ..close(),
        fillOf(const Color(0xFF2B6C7C)),
      );
    }
    c.restore();

    final sh = shine?.value ?? 0;
    if (sh > 0 && sh < 1) {
      c
        ..save()
        ..clipPath(body)
        ..drawPath(
          poly([
            -150 + 300 * sh,
            -90,
            -110 + 300 * sh,
            -90,
            -150 + 300 * sh,
            90,
            -190 + 300 * sh,
            90,
          ]),
          fillOf(Colors.white.withValues(alpha: .55)),
        )
        ..restore();
    }
  }

  void _light(Canvas c, double t) {
    const lamp = Color(0xFFFFD27A);
    void glow(Offset at, double r, [double a = .7]) =>
        (Glows()..add(at, r, const Color(0xFFFFC55C).withValues(alpha: a)))
            .paint(c);
    void tower(double x, double y, double h, double w) {
      c
        ..drawPath(
          poly([x - w, y, x - w * .6, y - h, x + w * .6, y - h, x + w, y]),
          fillOf(const Color(0xFFF3EBDA)),
        )
        ..drawRect(
          Rect.fromLTRB(x - w * .78, y - h * .56, x + w * .78, y - h * .34),
          fillOf(const Color(0xFFD5694E)),
        )
        ..drawRect(
          Rect.fromLTRB(x - w * .55, y - h - 8, x + w * .55, y - h),
          fillOf(lamp),
        )
        ..drawPath(
          poly([x - w * .8, y - h - 8, x, y - h - 17, x + w * .8, y - h - 8]),
          fillOf(const Color(0xFF7E3A30)),
        );
      glow(Offset(x, y - h - 4), 26);
    }

    void beam(double x, double y, double a, double len) {
      for (final side in [0.0, math.pi]) {
        final d = a + side;
        c.drawPath(
          poly([
            x, y, //
            x + math.cos(d - .13) * len, y + math.sin(d - .13) * len, //
            x + math.cos(d + .13) * len, y + math.sin(d + .13) * len,
          ]),
          fillOf(const Color(0xFFFFE2A0).withValues(alpha: .34)),
        );
      }
    }

    switch (rank) {
      case Rank.watcher:
        glow(const Offset(0, 4), 30 + 2 * math.sin(t * 2));
        c.drawCircle(const Offset(0, 4), 5, fillOf(const Color(0xFFFFEBBD)));
      case Rank.lampHand:
        glow(const Offset(0, 4), 40);
        c
          ..drawRRect(
            RRect.fromLTRBR(-12, -12, 12, 20, const Radius.circular(4)),
            fillOf(lamp),
          )
          ..drawRRect(
            RRect.fromLTRBR(-12, -12, 12, 20, const Radius.circular(4)),
            lineOf(const Color(0xFF7C5833), 4),
          )
          ..drawArc(
            const Rect.fromLTRB(-9, -26, 9, -8),
            math.pi,
            math.pi,
            false,
            lineOf(const Color(0xFF7C5833), 4),
          );
      case Rank.mate:
        tower(0, 26, 30, 11);
      case Rank.keeper:
        beam(0, -14, .06 * math.sin(t * .6), 60);
        tower(0, 26, 38, 12);
      case Rank.fogWarden:
        beam(0, -14, -.3 + .1 * math.sin(t * .5), 64);
        tower(0, 26, 38, 12);
        for (var i = 0; i < 3; i++) {
          c.drawLine(
            Offset(-40 + i * 7 + 4 * math.sin(t * .5 + i), 2 + i * 9),
            Offset(14 + i * 12, 2 + i * 9),
            lineOf(const Color(0xFFDCE9EC).withValues(alpha: .6), 5),
          );
        }
      case Rank.stormWarden:
        c.drawPath(
          smooth([
            -50,
            -20,
            -40,
            -36,
            -22,
            -34,
            -8,
            -44,
            12,
            -36,
            30,
            -42,
            50,
            -28,
            50,
            -50,
            -50,
            -50,
          ], close: true),
          fillOf(const Color(0xFF56718A)),
        );
        c.drawPath(
          poly([26, -34, 16, -14, 24, -14, 18, 4, 36, -18, 27, -18, 34, -34]),
          fillOf(const Color(0xFFFFE08F)),
        );
        tower(-10, 26, 38, 12);
      case Rank.harbourMaster:
        tower(-22, 26, 34, 10);
        for (final (x, k) in const [(10.0, 1.0), (30.0, .7)]) {
          c
            ..drawPath(
              poly([x, 20 - 26 * k, x + 13 * k, 20, x, 20]),
              fillOf(const Color(0xFFF7F1E3)),
            )
            ..drawPath(
              poly([
                x - 10 * k,
                22,
                x + 15 * k,
                22,
                x + 9 * k,
                29,
                x - 6 * k,
                29,
              ]),
              fillOf(const Color(0xFFD5694E)),
            );
        }
      case Rank.coastKeeper:
        beam(0, -16, .22 * math.sin(t * .5), 70);
        tower(0, 26, 40, 12);
        for (var i = 0; i < 7; i++) {
          final o = Offset(-39 + i * 13.0, 22 - 3 * math.sin(i * 1.0));
          if (i == 3) continue;
          glow(o, 11, .8);
          c.drawCircle(o, 2, fillOf(const Color(0xFFFFEBBD)));
        }
    }
  }

  void _frame(Canvas c, double t) {
    if (!lit) return;
    switch (frame) {
      case ShopItem.frameRope:
        c.drawCircle(Offset.zero, 89, lineOf(const Color(0xFFA98455), 10));
        for (var i = 0; i < 40; i++) {
          final a = i * math.pi / 20;
          c.drawLine(
            Offset(math.cos(a) * 85, math.sin(a) * 85),
            Offset(math.cos(a + .09) * 93, math.sin(a + .09) * 93),
            lineOf(const Color(0xFFE3C894), 3),
          );
        }
      case ShopItem.frameShell:
        for (var i = 0; i < 12; i++) {
          c
            ..save()
            ..rotate(i * math.pi / 6)
            ..translate(0, -86);
          if (i.isEven) {
            c.drawPath(
              Path()
                ..moveTo(0, 9)
                ..quadraticBezierTo(-15, -2, -9, -9)
                ..quadraticBezierTo(0, -14, 9, -9)
                ..quadraticBezierTo(15, -2, 0, 9),
              fillOf(const Color(0xFFF6CFC0)),
            );
            for (final x in [-5.0, 0.0, 5.0]) {
              c.drawLine(
                const Offset(0, 7),
                Offset(x, -8),
                lineOf(const Color(0xFFD69B88), 1.4),
              );
            }
          } else {
            c.drawCircle(Offset.zero, 4.5, fillOf(const Color(0xFFF7F1E3)));
          }
          c.restore();
        }
      case ShopItem.frameKelp:
        for (final side in [-1.0, 1.0]) {
          for (var i = 0; i < 11; i++) {
            final a = math.pi / 2 + side * (.15 + i * .245);
            final o = Offset(math.cos(a) * 86, math.sin(a) * 86);
            c
              ..save()
              ..translate(o.dx, o.dy)
              ..rotate(a + side * (.5 + .1 * math.sin(t + i)))
              ..drawOval(
                const Rect.fromLTRB(-3, -5, 17, 5),
                fillOf(
                  i.isEven ? const Color(0xFF5E9A74) : const Color(0xFF7DB58A),
                ),
              )
              ..restore();
          }
        }
      default:
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.rank != rank ||
      old.frame != frame ||
      old.lit != lit ||
      old.dark != dark;
}
