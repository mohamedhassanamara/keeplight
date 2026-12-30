import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/milestones.dart';
import '../domain/time.dart';
import '../theme/theme.dart';
import 'common.dart';
import 'motion.dart';

/// Animated ring showing a 0..1 fraction, with a big value in the middle.
class ProgressDial extends StatelessWidget {
  const ProgressDial({
    super.key,
    required this.fraction,
    required this.value,
    required this.caption,
    this.size = 210,
    this.stroke = 16,
  });

  final double fraction;
  final String value;
  final String caption;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value $caption',
    excludeSemantics: true,
    child: SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: fraction.clamp(0, 1)),
        duration: reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, progress, child) => CustomPaint(
          painter: _RingPainter(progress: progress, stroke: stroke),
          child: child,
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    fontFeatures: tabularFigures,
                  ),
                ),
                Text(caption.toUpperCase(), style: kickerStyle),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.stroke});
  final double progress;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2 - 6;

    // Soft inner disc.
    canvas.drawCircle(
      center,
      radius - stroke,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Tick marks around the dial.
    final tick = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi;
      final inner = radius - stroke / 2 - (i % 5 == 0 ? 10 : 6);
      final outer = radius - stroke / 2 - 3;
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * inner,
        center + Offset(math.cos(a), math.sin(a)) * outer,
        tick,
      );
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.surfaceAlt
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (progress <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress;
    final shader = SweepGradient(
      transform: const GradientRotation(-math.pi / 2 - 0.25),
      colors: const [Color(0xFF22D3EE), Color(0xFF22D3EE), AppColors.primary],
      stops: [0, 0.04, (progress + 0.04).clamp(0.05, 1.0)],
    ).createShader(rect);

    // Glow pass, then the crisp arc.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );

    // Bright knob at the end of the arc.
    final end = -math.pi / 2 + sweep;
    canvas.drawCircle(
      center + Offset(math.cos(end), math.sin(end)) * radius,
      stroke * 0.28,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.stroke != stroke;
}

/// Big SOS button with expanding ripples. Respects "reduce motion".
class SosButton extends StatefulWidget {
  const SosButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton>
    with SingleTickerProviderStateMixin {
  static const _size = 156.0;
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _ripple(double t) {
    final e = Curves.easeOutCubic.transform(t);
    return IgnorePointer(
      child: Transform.scale(
        scale: 1 + e * 0.62,
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.sos.withValues(alpha: 0.55 * (1 - t)),
              width: 2,
            ),
            color: AppColors.sos.withValues(alpha: 0.12 * (1 - t)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: _size * 1.7,
      height: _size * 1.7,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = _pulse.value;
          final animate = _pulse.isAnimating;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (animate) _ripple(t),
              if (animate) _ripple((t + 0.5) % 1),
              Transform.scale(
                scale: 1 + 0.025 * math.sin(t * 2 * math.pi),
                child: Semantics(
                  button: true,
                  label: 'SOS. Start a 3-minute craving session',
                  excludeSemantics: true,
                  child: Pressable(
                    onTap: widget.onPressed,
                    scale: 0.93,
                    child: Container(
                      width: _size,
                      height: _size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          center: Alignment(-0.3, -0.4),
                          radius: 1.0,
                          colors: [
                            Color(0xFFFF7A7A),
                            AppColors.sos,
                            Color(0xFFB91C1C),
                          ],
                          stops: [0, 0.55, 1],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.sos.withValues(alpha: 0.45),
                            blurRadius: 36,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.waves_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3,
                            ),
                          ),
                          Text(
                            'Ride the wave',
                            style: TextStyle(
                              color: Color(0xFFFFE4E4),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class NextMilestoneCard extends StatelessWidget {
  const NextMilestoneCard({super.key, required this.progress, this.onTap});
  final MilestoneProgress progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (progress.fraction * 100).round();
    final countdown = formatCountdown(progress.remainingMs);
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: onTap != null,
      label:
          'Next milestone ${progress.next.label}, ${progress.next.title}. $pct percent there. $countdown to go.',
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: Container(
          padding: const EdgeInsets.all(Spacing.lg + 2),
          decoration: cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              Row(
                spacing: Spacing.md,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(Radii.md),
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: AppColors.warning,
                      size: 22,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NEXT MILESTONE · ${progress.next.label.toUpperCase()}',
                          style: kickerStyle,
                        ),
                        Text(
                          progress.next.title,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.xs),
              ProgressTrack(fraction: progress.fraction, height: 10),
              Text(
                '$countdown to go',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: FontSizes.small,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
