import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../domain/sos.dart';
import '../../domain/time.dart';
import '../../domain/types.dart';
import '../../services/haptics.dart';
import '../../store/app_store.dart';
import '../../theme/theme.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import 'focus_games.dart';
import 'voice_phase.dart';

/// Changing the key remounts [SosSession], so "Another round" restarts the clock,
/// the breathing cycle, the game and the "logged once" guard with zero reset code.
class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  int _runId = 0;

  @override
  Widget build(BuildContext context) => SosSession(
    key: ValueKey(_runId),
    onRestart: () => setState(() => _runId++),
  );
}

class SosSession extends StatefulWidget {
  const SosSession({super.key, required this.onRestart});
  final VoidCallback onRestart;

  @override
  State<SosSession> createState() => _SosSessionState();
}

class _SosSessionState extends State<SosSession> {
  // Wall-clock timing: ticks are not exact, but DateTime.now() is,
  // so the session always ends at 180 s.
  final _start = DateTime.now();
  Timer? _clock;
  int _elapsedMs = 0;

  Timer? _breathTimer;
  int _breathIndex = 0;
  bool _boxPattern = false;

  int _correct = 0;
  int _answered = 0;
  int _releases = 0;
  FocusGame _game = FocusGame.colors;
  DateTime? _holdingSince;
  final _affirmation = pickAffirmation();
  bool _logged = false;
  SosPhase _phase = SosPhase.breathe;

  bool get _done => _elapsedMs >= sosTotalMs;
  List<BreathStep> get _steps => _boxPattern ? boxBreathing : physiologicalSigh;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((Object _) {});
    _clock = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    _runBreathStep();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _breathTimer?.cancel();
    WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }

  void _tick() {
    final elapsed = DateTime.now()
        .difference(_start)
        .inMilliseconds
        .clamp(0, sosTotalMs);
    final phase = sosPhaseAt(elapsed);
    setState(() => _elapsedMs = elapsed);
    if (phase != _phase) {
      _phase = phase;
      Haptics.phaseChanged();
      if (phase != SosPhase.breathe) _breathTimer?.cancel();
    }
    if (_done) {
      _clock?.cancel();
      _breathTimer?.cancel();
      _complete();
    }
  }

  /// A tiny state machine: state = current step, transition = a cancellable timer.
  void _runBreathStep() {
    _breathTimer?.cancel();
    if (_phase != SosPhase.breathe || _done) return;
    final step = _steps[_breathIndex % _steps.length];
    Haptics.breathStep(step.kind);
    _breathTimer = Timer(Duration(milliseconds: step.durationMs), () {
      if (!mounted) return;
      setState(() => _breathIndex = (_breathIndex + 1) % _steps.length);
      _runBreathStep();
    });
  }

  void _setPattern(bool box) {
    if (box == _boxPattern) return;
    setState(() {
      _boxPattern = box;
      _breathIndex = 0;
    });
    _runBreathStep();
  }

  /// Logs exactly one resisted event when the clock completes.
  Future<void> _complete() async {
    if (_logged) return;
    _logged = true;
    Haptics.sessionComplete();
    try {
      await context.read<AppStore>().logEvent(
        CravingEvent(
          type: EventType.resisted,
          at: DateTime.now().millisecondsSinceEpoch,
          cigarettes: 0,
          source: EventSource.sos,
        ),
      );
    } catch (e) {
      if (mounted) {
        await infoDialog(context, 'Could not save this session', '$e');
      }
    }
  }

  Future<void> _confirmLeave() async {
    if (_done) {
      context.pop();
      return;
    }
    final leave = await confirmDialog(
      context,
      title: 'Leave this session?',
      message: "That's okay. This session won't be logged.",
      cancelLabel: 'Stay',
      confirmLabel: 'Leave',
    );
    if (leave && mounted) context.pop();
  }

  void _recordAnswer(bool correct) => setState(() {
    _answered++;
    if (correct) _correct++;
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Android back: confirm during the session, close freely after it
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: AmbientBackground(
          tint: switch (_phase) {
            _ when _done => AppColors.success,
            SosPhase.breathe => AppColors.primary,
            SosPhase.focus => const Color(0xFFA78BFA),
            SosPhase.voice => const Color(0xFF22D3EE),
          },
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xl),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: _done ? _summary() : _session(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary() => SosComplete(
    key: const ValueKey('summary'),
    correct: _correct,
    answered: _answered,
    releases: _releases,
    onBack: () => context.pop(),
    onRestart: widget.onRestart,
  );

  Widget _session() {
    final step = _steps[_breathIndex % _steps.length];
    return Column(
      key: const ValueKey('session'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: Spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.lg,
            children: [
              Expanded(child: SosProgressBar(elapsedMs: _elapsedMs)),
              IconButton(
                tooltip: 'Leave session',
                onPressed: _confirmLeave,
                icon: const Icon(Icons.close, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        Expanded(
          // Games sit at the top so the picker never jumps between games of different heights.
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: _phase == SosPhase.focus
                ? Alignment.topCenter
                : Alignment.center,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                top: _phase == SosPhase.focus ? Spacing.xl : 0,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.04),
                      end: Offset.zero,
                    ).animate(a),
                    child: c,
                  ),
                ),
                child: switch (_phase) {
                  SosPhase.breathe => Column(
                    key: const ValueKey('breathe'),
                    spacing: Spacing.xl,
                    children: [
                      ChoiceChips<bool>(
                        options: const [false, true],
                        value: _boxPattern,
                        onChanged: _setPattern,
                        labelFor: (box) => box ? 'Box' : 'Sigh',
                      ),
                      BreathingCircle(step: step),
                    ],
                  ),
                  SosPhase.focus => Column(
                    key: const ValueKey('focus'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Spacing.lg,
                    children: [
                      FocusGamePicker(
                        value: _game,
                        onChanged: (g) => setState(() => _game = g),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: buildFocusGame(_game, _recordAnswer),
                      ),
                    ],
                  ),
                  SosPhase.voice => VoicePhase(
                    key: const ValueKey('voice'),
                    affirmation: _affirmation,
                  ),
                },
              ),
            ),
          ),
        ),
        // Flutter delivers each pointer independently, so the anchor stays
        // holdable with one thumb while the other plays the focus game.
        Padding(
          padding: const EdgeInsets.only(bottom: Spacing.xl, top: Spacing.md),
          child: HoldAnchor(
            holdingSince: _holdingSince,
            onHold: () => setState(() => _holdingSince = DateTime.now()),
            onRelease: () => setState(() {
              _holdingSince = null;
              _releases++;
            }),
          ),
        ),
      ],
    );
  }
}

class SosProgressBar extends StatelessWidget {
  const SosProgressBar({super.key, required this.elapsedMs});
  final int elapsedMs;

  @override
  Widget build(BuildContext context) {
    final remaining = (sosTotalMs - elapsedMs).clamp(0, sosTotalMs);
    return Semantics(
      label: '${formatCountdown(remaining)} left in this session',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Spacing.xs,
        children: [
          // Each segment's flex is its duration, so the bar is proportional: 60 s, 75 s, 45 s.
          Row(
            spacing: 4,
            children: [
              for (final p in sosPhases)
                Expanded(
                  flex: (p.endMs - p.startMs) ~/ 1000,
                  child: ProgressTrack(
                    fraction: phaseFraction(p, elapsedMs),
                    height: 6,
                  ),
                ),
            ],
          ),
          Row(
            spacing: 4,
            children: [
              for (final p in sosPhases)
                Expanded(
                  flex: (p.endMs - p.startMs) ~/ 1000,
                  child: Text(
                    p.title,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          Text(
            '${formatCountdown(remaining)} left',
            style: const TextStyle(
              color: AppColors.text,
              fontSize: FontSizes.small,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class BreathingCircle extends StatelessWidget {
  const BreathingCircle({super.key, required this.step});
  final BreathStep step;
  static const _size = 270.0;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    final exhale = step.kind == BreathStepKind.exhale;
    return Column(
      spacing: Spacing.xl,
      children: [
        SizedBox(
          width: _size,
          height: _size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.45, end: step.scale),
            duration: reduce
                ? Duration.zero
                : Duration(milliseconds: step.durationMs),
            curve: exhale ? Curves.easeInOutSine : Curves.easeOutQuad,
            builder: (context, scale, _) => CustomPaint(
              painter: _OrbPainter(scale: scale),
              child: Center(
                child: _StepCountdown(
                  key: ValueKey(step),
                  seconds: (step.durationMs / 1000).ceil(),
                ),
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Semantics(
            key: ValueKey(step.label),
            liveRegion: true,
            child: Text(
              step.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: FontSizes.title,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({required this.scale});
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    final r = maxR * scale * 0.86;

    // Guide ring at full size.
    canvas.drawCircle(
      c,
      maxR * 0.86,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.border,
    );
    // Halos trail behind the orb.
    for (var i = 2; i >= 1; i--) {
      canvas.drawCircle(
        c,
        r * (1 + i * 0.09),
        Paint()
          ..color = AppColors.primary.withValues(
            alpha: 0.05 + 0.04 * (3 - i) * scale,
          ),
      );
    }
    // Glow.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = AppColors.primary.withValues(alpha: 0.35 * scale)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
    );
    // Orb body.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [Color(0xFF7FF5E0), Color(0xFF14B8A6), Color(0xFF0F3F3B)],
          stops: [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Orbiting sparkles.
    for (var i = 0; i < 6; i++) {
      final a = i / 6 * 2 * math.pi + scale * math.pi;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r + 14),
        2.5,
        Paint()..color = Colors.white.withValues(alpha: 0.25 + 0.5 * scale),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.scale != scale;
}

/// Counts down the seconds of the current breathing step.
class _StepCountdown extends StatefulWidget {
  const _StepCountdown({super.key, required this.seconds});
  final int seconds;

  @override
  State<_StepCountdown> createState() => _StepCountdownState();
}

class _StepCountdownState extends State<_StepCountdown> {
  late int _left = widget.seconds;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left <= 1) {
        _t?.cancel();
        return;
      }
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      '$_left',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.85),
        fontSize: 44,
        fontWeight: FontWeight.w800,
        fontFeatures: tabularFigures,
      ),
    ),
  );
}

/// "Press & hold to ride the wave". Releasing only warns; it never stops the session.
class HoldAnchor extends StatelessWidget {
  const HoldAnchor({
    super.key,
    required this.holdingSince,
    required this.onHold,
    required this.onRelease,
  });

  /// Set by the session while a finger is down; the session's clock rebuilds this every tick.
  final DateTime? holdingSince;
  final VoidCallback onHold;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final holding = holdingSince != null;
    final held = holding
        ? DateTime.now().difference(holdingSince!).inSeconds
        : 0;
    return Semantics(
      button: true,
      selected: holding,
      label: 'Ride the wave anchor',
      hint: 'Optional. Press and hold with your thumb while the session runs.',
      excludeSemantics: true,
      // A raw Listener does not compete in the gesture arena, so a second
      // finger can tap the game while this one holds.
      child: Listener(
        onPointerDown: (_) {
          if (holding) return;
          Haptics.tap();
          onHold();
        },
        onPointerUp: (_) {
          if (!holding) return;
          Haptics.anchorReleased();
          onRelease();
        },
        onPointerCancel: (_) {
          if (holding) onRelease();
        },
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: holding ? 1 : 0),
          duration: const Duration(milliseconds: 250),
          builder: (context, fill, _) => Transform.scale(
            scale: 0.95 + fill * 0.05,
            child: Container(
              constraints: const BoxConstraints(minHeight: 66),
              padding: const EdgeInsets.symmetric(
                vertical: Spacing.lg,
                horizontal: Spacing.xl,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color.lerp(AppColors.surface, AppColors.primaryDim, fill)!,
                    Color.lerp(
                      AppColors.surface,
                      const Color(0xFF0E3B47),
                      fill,
                    )!,
                  ],
                ),
                borderRadius: BorderRadius.circular(Radii.pill),
                border: Border.all(
                  color: Color.lerp(AppColors.border, AppColors.primary, fill)!,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35 * fill),
                    blurRadius: 24,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Spacing.sm,
                children: [
                  Icon(
                    holding ? Icons.waves_rounded : Icons.touch_app_rounded,
                    color: holding ? AppColors.primary : AppColors.textMuted,
                    size: 22,
                  ),
                  Text(
                    holding
                        ? 'Riding the wave · ${held}s'
                        : 'Press & hold to ride the wave',
                    style: TextStyle(
                      color: holding ? AppColors.primary : AppColors.textMuted,
                      fontSize: FontSizes.body,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SosComplete extends StatelessWidget {
  const SosComplete({
    super.key,
    required this.correct,
    required this.answered,
    required this.releases,
    required this.onBack,
    required this.onRestart,
  });

  final int correct;
  final int answered;
  final int releases;
  final VoidCallback onBack;
  final VoidCallback onRestart;

  Widget _chip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Spacing.md,
      vertical: Spacing.sm,
    ),
    decoration: cardDecoration(radius: Radii.pill),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.xs,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: FontSizes.small,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ConfettiBurst(
    child: Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            const Entrance(child: Center(child: BrandMark(size: 132))),
            Entrance(
              index: 1,
              child: Semantics(
                header: true,
                child: const Text(
                  'You rode the wave.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
            const Entrance(
              index: 2,
              child: Text(
                "One more craving resisted. It's in your log.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: FontSizes.body,
                ),
              ),
            ),
            Entrance(
              index: 3,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  if (answered > 0)
                    _chip(
                      Icons.psychology_rounded,
                      'Focus: $correct of $answered',
                    ),
                  _chip(
                    Icons.touch_app_rounded,
                    'Anchor released $releases ${releases == 1 ? 'time' : 'times'}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Entrance(
              index: 4,
              child: PrimaryButton(
                title: 'Back to Today',
                icon: Icons.home_rounded,
                onPressed: onBack,
              ),
            ),
            Entrance(
              index: 5,
              child: PrimaryButton(
                variant: ButtonVariant.secondary,
                icon: Icons.replay_rounded,
                title: 'Still craving? Another round',
                onPressed: onRestart,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
