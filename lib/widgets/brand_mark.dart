import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Intercept's mark: a progress ring around a rising wave.
///
/// The same painter draws the launcher icons (see tool/generate_icons_test.dart)
/// and the in-app brand moments, so they always match.
class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter({
    this.background = BrandBackground.square,
    this.markScale = 1,
    this.phase = 0,
    this.ringProgress = 0.82,
  });

  final BrandBackground background;

  /// Scale of the ring + wave relative to the canvas (adaptive icons need ~0.62).
  final double markScale;

  /// 0..1 shifts the wave horizontally; animate it for a living mark.
  final double phase;

  /// How much of the ring is drawn, 0..1.
  final double ringProgress;

  static const navyTop = Color(0xFF13254A);
  static const navyBottom = Color(0xFF060B16);
  static const teal = Color(0xFF5EEAD4);
  static const cyan = Color(0xFF22D3EE);
  static const deepTeal = Color(0xFF0F766E);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & size;

    if (background != BrandBackground.none) {
      final bg = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [navyTop, navyBottom],
        ).createShader(rect);
      if (background == BrandBackground.rounded) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(s * 0.225)),
          bg,
        );
      } else if (background == BrandBackground.circle) {
        canvas.drawCircle(rect.center, s / 2, bg);
      } else {
        canvas.drawRect(rect, bg);
      }
      // Soft teal glow behind the mark.
      canvas.drawCircle(
        rect.center,
        s * 0.42 * markScale,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  teal.withValues(alpha: 0.22),
                  teal.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(
                  center: rect.center,
                  radius: s * 0.42 * markScale,
                ),
              ),
      );
    }

    final c = rect.center;
    final ringR = s * 0.32 * markScale;
    final stroke = s * 0.065 * markScale;

    // Track.
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.10),
    );
    // Progress arc.
    final arcRect = Rect.fromCircle(center: c, radius: ringR);
    final sweep = 2 * math.pi * ringProgress.clamp(0.0, 1.0);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          // Rotated back a little so the round start cap stays in the first color.
          transform: const GradientRotation(-math.pi / 2 - 0.3),
          colors: const [cyan, cyan, teal],
          stops: [0, 0.05, (ringProgress + 0.05).clamp(0.06, 1.0)],
        ).createShader(arcRect),
    );

    // Wave inside the ring.
    final innerR = ringR - stroke * 1.25;
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: c, radius: innerR)),
    );
    final waterTop = c.dy - innerR * 0.02;
    _wave(
      canvas,
      c,
      innerR,
      waterTop - innerR * 0.10,
      phase + 0.35,
      0.10,
      Paint()..color = teal.withValues(alpha: 0.35),
    );
    _wave(
      canvas,
      c,
      innerR,
      waterTop,
      phase,
      0.13,
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [teal, deepTeal],
            ).createShader(
              Rect.fromLTRB(
                c.dx - innerR,
                waterTop - innerR * 0.2,
                c.dx + innerR,
                c.dy + innerR,
              ),
            ),
    );
    canvas.restore();
  }

  void _wave(
    Canvas canvas,
    Offset c,
    double r,
    double y,
    double phase,
    double amp,
    Paint paint,
  ) {
    final path = Path()..moveTo(c.dx - r, c.dy + r);
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = c.dx - r + 2 * r * t;
      final dy = math.sin((t * 1.6 + phase) * 2 * math.pi) * r * amp;
      path.lineTo(x, y + dy);
    }
    path
      ..lineTo(c.dx + r, c.dy + r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) =>
      old.phase != phase ||
      old.ringProgress != ringProgress ||
      old.background != background ||
      old.markScale != markScale;
}

enum BrandBackground { none, square, rounded, circle }

/// Animated brand mark: the wave drifts and the ring fills in on first build.
class BrandMark extends StatefulWidget {
  const BrandMark({
    super.key,
    this.size = 120,
    this.background = BrandBackground.rounded,
  });
  final double size;
  final BrandBackground background;

  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark> with TickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _ring.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _wave.stop();
      _ring.value = 1;
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: Listenable.merge([_wave, _ring]),
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: BrandMarkPainter(
            background: widget.background,
            phase: _wave.value,
            ringProgress: 0.82 * Curves.easeOutCubic.transform(_ring.value),
          ),
        ),
      ),
    );
  }
}
