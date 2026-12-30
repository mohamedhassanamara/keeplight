import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/echo.dart';
import '../../domain/number_stroop.dart';
import '../../domain/stroop.dart';
import '../../services/haptics.dart';
import '../../theme/theme.dart';
import '../../widgets/motion.dart';

enum FocusGame {
  colors('Colors', Icons.palette_rounded),
  numbers('Numbers', Icons.pin_rounded),
  bubbles('Bubbles', Icons.bubble_chart_rounded),
  echo('Echo', Icons.grid_view_rounded);

  const FocusGame(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Horizontal picker of focus games.
class FocusGamePicker extends StatelessWidget {
  const FocusGamePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final FocusGame value;
  final ValueChanged<FocusGame> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Spacing.sm,
    children: [
      for (final g in FocusGame.values)
        Expanded(
          child: Semantics(
            button: true,
            selected: g == value,
            label: '${g.label} game',
            excludeSemantics: true,
            child: Pressable(
              onTap: g == value ? null : () => onChanged(g),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(vertical: Spacing.sm + 2),
                decoration: BoxDecoration(
                  color: g == value
                      ? AppColors.primaryDim
                      : AppColors.surface.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(
                    color: g == value ? AppColors.primary : AppColors.border,
                  ),
                ),
                child: Column(
                  spacing: 2,
                  children: [
                    Icon(
                      g.icon,
                      size: 20,
                      color: g == value
                          ? AppColors.primary
                          : AppColors.textMuted,
                    ),
                    Text(
                      g.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: g == value
                            ? AppColors.primary
                            : AppColors.textMuted,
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
}

/// Builds the selected game.
Widget buildFocusGame(FocusGame game, ValueChanged<bool> onAnswer) =>
    switch (game) {
      FocusGame.colors => StroopGame(
        key: const ValueKey('colors'),
        onAnswer: onAnswer,
      ),
      FocusGame.numbers => NumberStroopGame(
        key: const ValueKey('numbers'),
        onAnswer: onAnswer,
      ),
      FocusGame.bubbles => BubbleGame(
        key: const ValueKey('bubbles'),
        onAnswer: onAnswer,
      ),
      FocusGame.echo => EchoPadGame(
        key: const ValueKey('echo'),
        onAnswer: onAnswer,
      ),
    };

// ---------------------------------------------------------------------------
// Shared bits

/// Streak counter + feedback line used by the answer-based games.
class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.streak,
    required this.feedback,
    required this.good,
  });
  final int streak;
  final String feedback;
  final bool? good;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.xs,
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (c, a) => ScaleTransition(
          scale: a,
          child: FadeTransition(opacity: a, child: c),
        ),
        child: streak >= 2
            ? Container(
                key: ValueKey(streak),
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: Spacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text(
                  'Streak ×$streak',
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              )
            : const SizedBox(height: 25),
      ),
      Semantics(
        liveRegion: true,
        child: Text(
          feedback,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: good == null
                ? AppColors.textMuted
                : good!
                ? AppColors.success
                : AppColors.danger,
            fontSize: FontSizes.small,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({required this.child, required this.onTap, this.height});
  final Widget child;
  final VoidCallback onTap;
  final double? height;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    haptic: false,
    scale: 0.94,
    child: Container(
      height: height,
      alignment: Alignment.center,
      decoration: cardDecoration(radius: Radii.lg),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Colors: the word "RED" printed in blue ink: tap the INK, not the word.

class StroopGame extends StatefulWidget {
  const StroopGame({super.key, required this.onAnswer});
  final ValueChanged<bool> onAnswer;

  @override
  State<StroopGame> createState() => _StroopGameState();
}

class _StroopGameState extends State<StroopGame> {
  StroopRound _round = makeRound();
  int _roundNo = 0;
  int _streak = 0;
  bool? _good;
  String _feedback = 'Tap the INK color, not the word.';

  void _answer(StroopColor c) {
    final correct = isCorrect(_round, c);
    correct ? Haptics.tap() : Haptics.anchorReleased();
    setState(() {
      _good = correct;
      _streak = correct ? _streak + 1 : 0;
      _feedback = correct
          ? 'Yes!'
          : 'The ink was ${_round.ink.word.toLowerCase()}.';
      _round = makeRound();
      _roundNo++;
    });
    widget.onAnswer(correct);
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.lg,
    children: [
      const Text(
        'What color is the ink?',
        style: TextStyle(color: AppColors.textMuted, fontSize: FontSizes.body),
      ),
      SizedBox(
        height: 96,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (c, a) => ScaleTransition(
            scale: Tween(
              begin: 0.7,
              end: 1.0,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
            child: FadeTransition(opacity: a, child: c),
          ),
          child: Semantics(
            key: ValueKey(_roundNo),
            label:
                'The word ${_round.word.word}, written in ${_round.ink.word}',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _round.word.word,
                style: TextStyle(
                  color: Color(_round.ink.argb),
                  fontSize: 68,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ),
      ),
      // Answer buttons are deliberately neutral: colored buttons would let you
      // match colors without reading, removing the interference.
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: Spacing.md,
        crossAxisSpacing: Spacing.md,
        childAspectRatio: 2.6,
        children: [
          for (final c in StroopColor.values)
            _AnswerTile(
              onTap: () => _answer(c),
              child: Text(
                c.word,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
        ],
      ),
      _ScoreLine(streak: _streak, feedback: _feedback, good: _good),
    ],
  );
}

// ---------------------------------------------------------------------------
// Numbers: tap the larger VALUE, ignore the printed size.

class NumberStroopGame extends StatefulWidget {
  const NumberStroopGame({super.key, required this.onAnswer});
  final ValueChanged<bool> onAnswer;

  @override
  State<NumberStroopGame> createState() => _NumberStroopGameState();
}

class _NumberStroopGameState extends State<NumberStroopGame> {
  NumberRound _round = makeNumberRound();
  int _roundNo = 0;
  int _streak = 0;
  bool? _good;
  String _feedback = 'Tap the larger NUMBER, not the larger print.';

  void _answer(Side side) {
    final correct = side == correctSide(_round);
    correct ? Haptics.tap() : Haptics.anchorReleased();
    final larger = _round.left > _round.right ? _round.left : _round.right;
    setState(() {
      _good = correct;
      _streak = correct ? _streak + 1 : 0;
      _feedback = correct ? 'Yes!' : '$larger was larger.';
      _round = makeNumberRound();
      _roundNo++;
    });
    widget.onAnswer(correct);
  }

  Widget _digit(Side side) {
    final value = side == Side.left ? _round.left : _round.right;
    final big = _round.bigSide == side;
    return Expanded(
      child: Semantics(
        button: true,
        label: '$value, printed ${big ? 'large' : 'small'}',
        excludeSemantics: true,
        child: _AnswerTile(
          height: 170,
          onTap: () => _answer(side),
          // The printed size IS the task, so system text scaling must not change it.
          child: MediaQuery.withNoTextScaling(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text(
                '$value',
                key: ValueKey('$_roundNo-$side'),
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w900,
                  fontSize: big ? 100 : 40,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.lg,
    children: [
      const Text(
        'Which value is larger?',
        style: TextStyle(color: AppColors.textMuted, fontSize: FontSizes.body),
      ),
      Row(
        spacing: Spacing.md,
        children: [_digit(Side.left), _digit(Side.right)],
      ),
      _ScoreLine(streak: _streak, feedback: _feedback, good: _good),
    ],
  );
}

// ---------------------------------------------------------------------------
// Bubbles: calm tap-to-pop. Each pop counts as a point.

class _Bubble {
  _Bubble({
    required this.x,
    required this.radius,
    required this.speed,
    required this.sway,
    required this.hue,
    required this.born,
  });
  final double x; // 0..1 across the field
  final double radius;
  final double speed; // fraction of the field height per second
  final double sway;
  final Color hue;
  final Duration born;
  bool popped = false;
  Duration? poppedAt;
  Offset? popPoint;
}

class BubbleGame extends StatefulWidget {
  const BubbleGame({super.key, required this.onAnswer});
  final ValueChanged<bool> onAnswer;

  @override
  State<BubbleGame> createState() => _BubbleGameState();
}

class _BubbleGameState extends State<BubbleGame>
    with SingleTickerProviderStateMixin {
  static const _fieldHeight = 340.0;
  static const _hues = [
    AppColors.primary,
    Color(0xFF22D3EE),
    Color(0xFFA78BFA),
    Color(0xFF60A5FA),
  ];

  final _rng = math.Random();
  final _bubbles = <_Bubble>[];
  late final Ticker _ticker = createTicker(_onTick);
  Duration _now = Duration.zero;
  Duration _nextSpawn = Duration.zero;
  int _pops = 0;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    _now = elapsed;
    if (elapsed >= _nextSpawn && _bubbles.where((b) => !b.popped).length < 9) {
      _bubbles.add(
        _Bubble(
          x: 0.1 + _rng.nextDouble() * 0.8,
          radius: 24 + _rng.nextDouble() * 18,
          speed: 0.12 + _rng.nextDouble() * 0.1,
          sway: 6 + _rng.nextDouble() * 12,
          hue: _hues[_rng.nextInt(_hues.length)],
          born: elapsed,
        ),
      );
      _nextSpawn = elapsed + Duration(milliseconds: 550 + _rng.nextInt(450));
    }
    _bubbles.removeWhere(
      (b) =>
          (b.popped &&
              elapsed - b.poppedAt! > const Duration(milliseconds: 450)) ||
          _centerOf(b).dy < -b.radius * 2,
    );
    setState(() {});
  }

  Offset _centerOf(_Bubble b) {
    final t = (_now - b.born).inMilliseconds / 1000;
    final y = _size.height + b.radius - t * b.speed * _size.height;
    final x = b.x * _size.width + math.sin(t * 1.6 + b.x * 10) * b.sway;
    return Offset(x, y);
  }

  void _tap(Offset p) {
    for (final b in _bubbles.reversed) {
      if (b.popped) continue;
      final c = _centerOf(b);
      if ((c - p).distance <= b.radius + 10) {
        b
          ..popped = true
          ..poppedAt = _now
          ..popPoint = c;
        Haptics.tap();
        setState(() => _pops++);
        widget.onAnswer(true);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.md,
    children: [
      const Text(
        'Pop the bubbles. Slow, steady taps.',
        style: TextStyle(color: AppColors.textMuted, fontSize: FontSizes.body),
      ),
      Semantics(
        label: 'Bubble field. $_pops popped.',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.lg),
          child: LayoutBuilder(
            builder: (context, constraints) {
              _size = Size(constraints.maxWidth, _fieldHeight);
              return Listener(
                onPointerDown: (e) => _tap(e.localPosition),
                child: Container(
                  height: _fieldHeight,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0E1A30), Color(0xFF0B2A33)],
                    ),
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(Radii.lg),
                  ),
                  child: CustomPaint(
                    painter: _BubblePainter(_bubbles, _centerOf, _now),
                    size: Size.infinite,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      Text(
        '$_pops popped',
        style: const TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w800,
          fontFeatures: tabularFigures,
        ),
      ),
    ],
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.bubbles, this.centerOf, this.now);
  final List<_Bubble> bubbles;
  final Offset Function(_Bubble) centerOf;
  final Duration now;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bubbles) {
      if (b.popped) {
        final t = ((now - b.poppedAt!).inMilliseconds / 450).clamp(0.0, 1.0);
        final c = b.popPoint!;
        canvas.drawCircle(
          c,
          b.radius * (1 + t * 0.8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * (1 - t)
            ..color = b.hue.withValues(alpha: 1 - t),
        );
        for (var i = 0; i < 8; i++) {
          final a = i / 8 * 2 * math.pi;
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * b.radius * (0.6 + t * 1.2),
            3 * (1 - t),
            Paint()..color = b.hue.withValues(alpha: 1 - t),
          );
        }
        continue;
      }
      final c = centerOf(b);
      final rect = Rect.fromCircle(center: c, radius: b.radius);
      canvas.drawCircle(
        c,
        b.radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            colors: [
              Colors.white.withValues(alpha: 0.35),
              b.hue.withValues(alpha: 0.28),
              b.hue.withValues(alpha: 0.10),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      canvas.drawCircle(
        c,
        b.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = b.hue.withValues(alpha: 0.7),
      );
      canvas.drawCircle(
        c + Offset(-b.radius * 0.35, -b.radius * 0.38),
        b.radius * 0.14,
        Paint()..color = Colors.white.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => true;
}

// ---------------------------------------------------------------------------
// Echo: watch the pads light up, then repeat the sequence.

class EchoPadGame extends StatefulWidget {
  const EchoPadGame({super.key, required this.onAnswer});
  final ValueChanged<bool> onAnswer;

  @override
  State<EchoPadGame> createState() => _EchoPadGameState();
}

class _EchoPadGameState extends State<EchoPadGame> {
  // Shapes as well as colors, so the game never depends on color vision.
  static const _pads = [
    (color: AppColors.primary, icon: Icons.circle, name: 'circle'),
    (
      color: Color(0xFFA78BFA),
      icon: Icons.change_history_rounded,
      name: 'triangle',
    ),
    (color: AppColors.warning, icon: Icons.square_rounded, name: 'square'),
    (color: Color(0xFF60A5FA), icon: Icons.star_rounded, name: 'star'),
  ];

  final _game = EchoGame();
  final _timers = <Timer>[];
  int? _lit;
  bool _showing = false;
  bool? _good;
  String _status = 'Watch the sequence…';

  @override
  void initState() {
    super.initState();
    _playSequence(const Duration(milliseconds: 700));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _after(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (mounted) f();
    }),
  );

  void _playSequence(Duration delay) {
    setState(() {
      _showing = true;
      _status = 'Watch the sequence…';
    });
    const on = Duration(milliseconds: 480);
    const gap = Duration(milliseconds: 180);
    var t = delay;
    for (final pad in _game.sequence) {
      _after(t, () {
        Haptics.tap();
        setState(() {
          _lit = pad;
          _status = 'Watch: ${_pads[pad].name}';
        });
      });
      _after(t + on, () => setState(() => _lit = null));
      t += on + gap;
    }
    _after(
      t,
      () => setState(() {
        _showing = false;
        _good = null;
        _status = 'Your turn: 0 of ${_game.length}';
      }),
    );
  }

  void _press(int pad) {
    if (_showing) return;
    setState(() => _lit = pad);
    _after(
      const Duration(milliseconds: 160),
      () => setState(() => _lit = null),
    );
    switch (_game.press(pad)) {
      case EchoResult.progress:
        Haptics.tap();
        setState(
          () => _status = 'Your turn: ${_game.position} of ${_game.length}',
        );
      case EchoResult.complete:
        Haptics.phaseChanged();
        widget.onAnswer(true);
        setState(() {
          _good = true;
          _status = 'Nice! Next: ${_game.length} steps';
        });
        _playSequence(const Duration(milliseconds: 900));
      case EchoResult.wrong:
        Haptics.anchorReleased();
        widget.onAnswer(false);
        setState(() {
          _good = false;
          _status = 'Not quite. A shorter one…';
        });
        _playSequence(const Duration(milliseconds: 1100));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.lg,
    children: [
      Text(
        _game.best > 0
            ? 'Repeat the pattern · best ${_game.best}'
            : 'Repeat the pattern',
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: FontSizes.body,
        ),
      ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: Spacing.md,
        crossAxisSpacing: Spacing.md,
        childAspectRatio: 1.35,
        children: [
          for (var i = 0; i < _pads.length; i++)
            Semantics(
              button: true,
              label: _pads[i].name,
              excludeSemantics: true,
              child: Pressable(
                onTap: _showing ? null : () => _press(i),
                haptic: false,
                scale: 0.93,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Radii.lg),
                    color: _lit == i
                        ? _pads[i].color.withValues(alpha: 0.85)
                        : _pads[i].color.withValues(alpha: 0.12),
                    border: Border.all(
                      color: _pads[i].color.withValues(
                        alpha: _lit == i ? 1 : 0.4,
                      ),
                      width: 2,
                    ),
                    boxShadow: _lit == i
                        ? [
                            BoxShadow(
                              color: _pads[i].color.withValues(alpha: 0.6),
                              blurRadius: 28,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    _pads[i].icon,
                    size: 40,
                    color: _lit == i
                        ? AppColors.bg
                        : _pads[i].color.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ),
        ],
      ),
      _ScoreLine(streak: 0, feedback: _status, good: _good),
    ],
  );
}
