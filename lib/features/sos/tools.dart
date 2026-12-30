import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../domain/sos.dart';
import '../../domain/types.dart';
import '../../services/media.dart';
import '../../services/native.dart';
import '../../store/app_store.dart';
import '../companion/gale.dart';
import '../plan/recorder.dart';

/// All ways through, always one tap away. What tends to work for this person
/// comes first and says so.
class ToolBar extends StatelessWidget {
  const ToolBar({
    super.key,
    required this.records,
    required this.order,
    required this.selected,
    required this.onPick,
  });
  final List<ToolRecord> records;
  final List<SosTool> order;
  final SosTool selected;
  final ValueChanged<SosTool> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final best = ([
      for (final r in records)
        if (r.known && r.rate >= .5) r,
    ]..sort((a, b) => b.rate.compareTo(a.rate))).take(2).map((r) => r.tool);
    return SizedBox(
      height: 62 + 34 * scale,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Row(
          children: [
            for (final t in order)
              () {
                final r = records.firstWhere((r) => r.tool == t);
                final helps = best.contains(t);
                final on = t == selected;
                return Press(
                  label: helps
                      ? tr('{tool}. Helped you {n} of {of} times.', {
                          'tool': t.label,
                          'n': r.helped,
                          'of': r.uses,
                        })
                      : t.label,
                  selected: on,
                  scale: .92,
                  onTap: () => onPick(t),
                  child: _Seen(
                    on: on,
                    width: 42 + 38 * scale,
                    child: Column(
                      spacing: 5,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AnimatedContainer(
                              duration: Motion.base,
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: on ? c.light : c.raised,
                              ),
                              child: Icon(
                                t.icon,
                                size: 25,
                                color: on ? c.onLight : c.text,
                              ),
                            ),
                            if (helps)
                              PositionedDirectional(
                                end: -2,
                                top: -2,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: c.sea,
                                    border: Border.all(
                                      color: c.ground,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Ic.check,
                                    size: 11,
                                    color: c.onSea,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          t.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Type.label.copyWith(
                            color: on ? c.text : c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
    );
  }
}

/// Scrolls itself into view when it is chosen.
class _Seen extends StatefulWidget {
  const _Seen({required this.on, required this.width, required this.child});
  final bool on;
  final double width;
  final Widget child;
  @override
  State<_Seen> createState() => _SeenState();
}

class _SeenState extends State<_Seen> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(_Seen old) {
    super.didUpdateWidget(old);
    if (!old.on) _show();
  }

  void _show() {
    if (!widget.on) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignment: .5,
          duration: Motion.of(context, Motion.base),
          curve: Motion.change,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: widget.width, child: widget.child);
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: Type.title, textAlign: TextAlign.center),
  );
}

// ------------------------------------------------------------------ breathe

/// The lamp above is the guide; here are its words, and something to hold.
class BreatheTool extends StatelessWidget {
  const BreatheTool({
    super.key,
    required this.breath,
    required this.holding,
    required this.onHold,
  });
  final ValueNotifier<Breath> breath;
  final bool holding;
  final ValueChanged<bool> onHold;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // The safety line must be visible without scrolling, also on a small phone.
    final tight = MediaQuery.sizeOf(context).height < 640;
    return Column(
      spacing: tight ? 8 : 14,
      children: [
        ValueListenableBuilder(
          valueListenable: breath,
          builder: (_, b, _) => Swap(
            resize: false,
            alignment: Alignment.center,
            child: Text(
              b.inhale ? tr('Breathe in') : tr('Slowly out'),
              key: ValueKey(b.inhale),
              style: Type.title.copyWith(fontSize: 34),
            ),
          ),
        ),
        SizedBox(
          height: tight ? 92 : 124,
          child: FittedBox(
            child: HoldPad(breath: breath, holding: holding, onHold: onHold),
          ),
        ),
        Text(
          tr(
            'Dizzy? Stop and breathe normally. Driving? Not now: stop somewhere safe first.',
          ),
          textAlign: TextAlign.center,
          style: Type.label.copyWith(
            color: c.muted,
            fontWeight: FontWeight.w400,
          ),
        ),
        Swap(
          child: Text(
            holding
                ? tr('The light holds with you.')
                : tr('Hold it, if you like something to hold.'),
            key: ValueKey(holding),
            textAlign: TextAlign.center,
            style: Type.small.copyWith(color: c.muted),
          ),
        ),
      ],
    );
  }
}

/// The anchor: a thumb can rest here for the whole ride. Letting go is fine.
class HoldPad extends StatelessWidget {
  const HoldPad({
    super.key,
    required this.breath,
    required this.holding,
    required this.onHold,
  });
  final ValueNotifier<Breath> breath;
  final bool holding;
  final ValueChanged<bool> onHold;

  void _down() {
    onHold(true);
    Feel.medium();
    Feel.say('hold');
  }

  void _up() {
    if (!holding) return;
    onHold(false);
    Feel.light();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: holding,
    label: tr('Hold'),
    hint: tr('Double tap to hold on or to let go'),
    onTap: () => holding ? _up() : _down(),
    child: Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: CustomPaint(
        size: const Size(124, 124),
        painter: _PadPainter(breath, holding, context.c),
        child: SizedBox(
          width: 124,
          height: 124,
          child: Icon(
            Ic.hand,
            size: 32,
            color: holding ? context.c.onLight : context.c.text,
          ),
        ),
      ),
    ),
  );
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.breath, this.on, this.c) : super(repaint: breath);
  final ValueNotifier<Breath> breath;
  final bool on;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.center(Offset.zero), l = breath.value.level;
    canvas
      ..drawCircle(
        m,
        40 + 21 * l,
        fillOf(c.light.withValues(alpha: on ? .3 : .14)),
      )
      ..drawCircle(m, 40, fillOf(on ? c.light : c.raised))
      ..drawCircle(m, 40 + 21 * l, lineOf(c.light, 2.5));
  }

  @override
  bool shouldRepaint(_PadPainter old) => old.on != on || old.c != c;
}

// ------------------------------------------------------------------- notice

/// Looking at the urge instead of fighting it, in seven small steps. The
/// steps are our own; the idea comes from acceptance and commitment therapy.
class NoticeTool extends StatefulWidget {
  const NoticeTool({super.key});
  @override
  State<NoticeTool> createState() => _NoticeToolState();
}

class _NoticeToolState extends State<NoticeTool> {
  int _step = 1;
  int? _where, _how;

  @override
  void initState() {
    super.initState();
    Feel.say('notice1');
  }

  void _next() {
    setState(() => _step = _step == 7 ? 1 : _step + 1);
    Feel.say('notice$_step');
    Feel.light();
  }

  @override
  Widget build(BuildContext context) {
    final places = [
      tr('Head'),
      tr('Jaw'),
      tr('Throat'),
      tr('Chest'),
      tr('Stomach'),
      tr('Hands'),
      tr('Everywhere'),
    ];
    final words = [
      tr('Tight'),
      tr('Warm'),
      tr('Heavy'),
      tr('Restless'),
      tr('Empty'),
      tr('Tingling'),
      tr('Hard to say'),
    ];
    Widget chips(List<String> from, int? on, ValueChanged<int> pick) => Choices(
      values: [for (var i = 0; i < from.length; i++) i],
      label: (i) => from[i],
      selected: on,
      center: true,
      onPick: (i) {
        pick(i);
        Timer(const Duration(milliseconds: 450), () {
          if (mounted) _next();
        });
      },
    );
    final said = switch (_step) {
      4 when _where != null && _where! < 6 => tr(
        'Breathe into it, once: {place}. Nothing has to change there.',
        {'place': places[_where!].toLowerCase()},
      ),
      _ => Content.line('notice$_step'),
    };
    return Column(
      spacing: 18,
      children: [
        Swap(
          child: Text(
            said,
            key: ValueKey(_step),
            textAlign: TextAlign.center,
            style: Type.title.copyWith(fontSize: 25),
          ),
        ),
        switch (_step) {
          2 => chips(places, _where, (i) => setState(() => _where = i)),
          3 => chips(words, _how, (i) => setState(() => _how = i)),
          _ => LampButton(
            _step == 7 ? tr('Once more') : tr('Next'),
            onTap: _next,
          ),
        },
        Semantics(
          label: tr('Step {n} of {of}', {'n': _step, 'of': 7}),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              for (var i = 1; i <= 7; i++)
                AnimatedContainer(
                  duration: Motion.base,
                  width: i == _step ? 20 : 7,
                  height: 7,
                  decoration: ShapeDecoration(
                    color: i <= _step ? context.c.light : context.c.line,
                    shape: const StadiumBorder(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------- focus

/// Two small games that need all of the attention and none of the skill.
class FocusTool extends StatefulWidget {
  const FocusTool({super.key});
  @override
  State<FocusTool> createState() => _FocusToolState();
}

class _FocusToolState extends State<FocusTool> {
  int _game = 0;

  @override
  void initState() {
    super.initState();
    Feel.say('focus');
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 16,
    children: [
      Swap(
        child: _game == 0
            ? const FlagGame(key: ValueKey(0))
            : const RowGame(key: ValueKey(1)),
      ),
      TextAction(
        _game == 0 ? tr('Try the lanterns') : tr('Try the flags'),
        onTap: () => setState(() => _game = 1 - _game),
      ),
    ],
  );
}

String flagName(Flag f) => switch (f) {
  Flag.sun => tr('Sun'),
  Flag.wave => tr('Wave'),
  Flag.stone => tr('Stone'),
  Flag.leaf => tr('Leaf'),
};

/// A flag with its own colour and its own sign.
class FlagArt extends StatelessWidget {
  const FlagArt(this.flag, {super.key, this.size = 44});
  final Flag flag;
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _FlagPainter(flag));
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.flag);
  final Flag flag;
  static const ink = Color(0xFF13222C);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 44);
    const m = Offset(22, 22);
    final (ground, sign) = switch (flag) {
      Flag.sun => (const Color(0xFFFFC55C), ink),
      Flag.wave => (const Color(0xFF8CC8EA), ink),
      Flag.stone => (const Color(0xFFF3A78F), ink),
      Flag.leaf => (const Color(0xFF9AD6A0), ink),
    };
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 44, 44),
        const Radius.circular(10),
      ),
      fillOf(ground),
    );
    switch (flag) {
      case Flag.sun:
        c.drawCircle(m, 8, fillOf(sign));
        for (var i = 0; i < 8; i++) {
          final d = Offset(
            math.cos(i * math.pi / 4),
            math.sin(i * math.pi / 4),
          );
          c.drawLine(m + d * 11.5, m + d * 15, lineOf(sign, 2.6));
        }
      case Flag.wave:
        for (final y in const [15.0, 22.0, 29.0]) {
          final p = Path()..moveTo(9, y);
          for (var x = 9.0; x < 34; x += 6.5) {
            p.quadraticBezierTo(
              x + 3.2,
              y + (((x - 9) ~/ 6.5).isEven ? -6 : 6),
              x + 6.5,
              y,
            );
          }
          c.drawPath(p, lineOf(sign, 2.8));
        }
      case Flag.stone:
        c.drawPath(
          poly([13, 32, 10, 20, 19, 11, 31, 14, 35, 26, 27, 33]),
          fillOf(sign),
        );
      case Flag.leaf:
        c
          ..drawPath(
            Path()
              ..moveTo(11, 33)
              ..quadraticBezierTo(9, 12, 34, 10)
              ..quadraticBezierTo(34, 33, 11, 33)
              ..close(),
            fillOf(sign),
          )
          ..drawLine(
            const Offset(13, 31),
            const Offset(28, 16),
            lineOf(ground, 2.2),
          );
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.flag != flag;
}

/// The word says one thing, the flag shows another. Answer the flag.
class FlagGame extends StatefulWidget {
  const FlagGame({super.key});
  @override
  State<FlagGame> createState() => _FlagGameState();
}

class _FlagGameState extends State<FlagGame> {
  final _random = math.Random();
  late FlagRound _now = nextFlag(_random);
  int _read = 0;
  Flag? _missed;

  void _tap(Flag f) {
    if (f == _now.flag) {
      Feel.light();
      Feel.play(Sfx.soft, volume: .7);
      setState(() {
        _read++;
        _missed = null;
        _now = nextFlag(_random, _now);
      });
    } else {
      Feel.tap();
      setState(() => _missed = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      spacing: 14,
      children: [
        Text(
          tr('Tap the flag you see, not the word'),
          textAlign: TextAlign.center,
          style: Type.strong,
        ),
        AnimatedSwitcher(
          duration: Motion.base,
          switchInCurve: Motion.enter,
          transitionBuilder: (w, a) => FadeTransition(
            opacity: a,
            child: Motion.reduced(context)
                ? w
                : SlideTransition(
                    position: Tween(
                      begin: const Offset(0, -.12),
                      end: Offset.zero,
                    ).animate(a),
                    child: w,
                  ),
          ),
          child: Semantics(
            key: ValueKey((_read, _now.flag)),
            label: tr('The flag shows: {flag}. The word on it says: {word}.', {
              'flag': flagName(_now.flag),
              'word': flagName(_now.word),
            }),
            excludeSemantics: true,
            child: Stack(
              // The word hangs from the edge and leaves the sign free.
              alignment: Alignment.bottomCenter,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 17),
                  child: FlagArt(_now.flag, size: 112),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 3,
                  ),
                  decoration: ShapeDecoration(
                    color: c.dark ? c.text : c.surface,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    flagName(_now.word),
                    style: Type.heading.copyWith(
                      color: const Color(0xFF13222C),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          spacing: 8,
          children: [
            for (final f in Flag.values)
              Expanded(
                child: Press(
                  label: flagName(f),
                  haptic: false,
                  onTap: () => _tap(f),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      spacing: 6,
                      children: [
                        FlagArt(f, size: 40),
                        FittedBox(child: Text(flagName(f), style: Type.label)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          _missed != null
              ? tr('That was the word. Look at the flag.')
              : _read == 0
              ? tr('Take your time.')
              : trn(_read, '{n} flag read', '{n} flags read'),
          style: Type.small.copyWith(color: c.muted),
        ),
      ],
    );
  }
}

/// Lanterns light up in a row. Repeat it.
class RowGame extends StatefulWidget {
  const RowGame({super.key});
  @override
  State<RowGame> createState() => _RowGameState();
}

class _RowGameState extends State<RowGame> {
  final _game = LanternGame();
  int? _lit;
  bool _showing = true;
  String? _say;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_show());
  }

  Future<void> _show() async {
    final run = ++_run;
    setState(() => _showing = true);
    await Future<void>.delayed(const Duration(milliseconds: 750));
    for (final i in [..._game.row]) {
      if (!mounted || run != _run) return;
      setState(() => _lit = i);
      Feel.play(Sfx.soft, volume: .6);
      await Future<void>.delayed(const Duration(milliseconds: 430));
      if (!mounted || run != _run) return;
      setState(() => _lit = null);
      await Future<void>.delayed(const Duration(milliseconds: 170));
    }
    if (mounted && run == _run) setState(() => _showing = false);
  }

  Future<void> _press(int i) async {
    if (_showing) return;
    Feel.light();
    setState(() => _lit = i);
    final r = _game.press(i);
    _say = switch (r) {
      null => tr('Yes. One more this time.'),
      false => tr('Nearly. Here is a shorter one.'),
      true => null,
    };
    if (r == null) Feel.play(Sfx.coin, volume: .7);
    if (r != true) setState(() => _showing = true);
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted) return;
    setState(() => _lit = null);
    if (r != true) await _show();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      spacing: 16,
      children: [
        Text(
          _showing
              ? tr('Watch the lanterns')
              : tr('Now you, in the same order'),
          style: Type.strong,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Press(
                  label: tr('Lantern {n}', {'n': i + 1}),
                  haptic: false,
                  onTap: _showing ? null : () => unawaited(_press(i)),
                  child: AnimatedContainer(
                    duration: Motion.quick,
                    height: 108,
                    decoration: BoxDecoration(
                      color: _lit == i ? c.light : c.raised,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: Type.number.copyWith(
                          color: _lit == i ? c.onLight : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          _say ??
              (_game.best == 0
                  ? tr('Three to begin with.')
                  : tr('Longest row: {n}', {'n': _game.best})),
          style: Type.small.copyWith(color: c.muted),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------- move

/// Two minutes in four parts. Gale does it too.
class MoveTool extends StatefulWidget {
  const MoveTool({super.key, required this.breath});

  /// Only used as a clock that repaints.
  final ValueNotifier<Breath> breath;
  @override
  State<MoveTool> createState() => _MoveToolState();
}

class _MoveToolState extends State<MoveTool>
    with SingleTickerProviderStateMixin {
  static const _each = 30;
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _each * 4),
  )..addListener(_step);
  int _part = -1;

  @override
  void initState() {
    super.initState();
    unawaited(_c.forward());
  }

  void _step() {
    final p = math.min(3, (_c.value * 4).floor());
    if (p == _part) return;
    setState(() => _part = p);
    Feel.say('move${p + 1}');
    Feel.medium();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final part = math.max(0, _part);
    final titles = [
      tr('Roll your shoulders'),
      tr('Walk on the spot'),
      tr('Push against a wall'),
      tr('Shake out your arms'),
    ];
    return Column(
      spacing: 14,
      children: [
        Swap(
          child: KeyedSubtree(
            key: ValueKey(part),
            child: _Title(
              _c.isCompleted ? tr('Two minutes done') : titles[part],
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final t = _c.value * _each * 4;
            final still = Motion.reduced(context) || _c.isCompleted;
            final (dx, dy, tilt) = still
                ? (0.0, 0.0, 0.0)
                : switch (part) {
                    0 => (
                      4 * math.sin(t * 2),
                      -3 * math.cos(t * 2).abs(),
                      .05 * math.sin(t * 2),
                    ),
                    1 => (
                      0.0,
                      -9 * math.sin(t * 5).abs(),
                      .07 * math.sin(t * 5),
                    ),
                    2 => (9 * (.5 + .5 * math.sin(t * 1.6)), 0.0, .16),
                    _ => (
                      2.4 * math.sin(t * 17),
                      -2 * math.sin(t * 6).abs(),
                      .06 * math.sin(t * 13),
                    ),
                  };
            return SizedBox(
              width: 138,
              height: 138,
              child: CustomPaint(
                painter: _Ring(_c.value, context.c),
                child: Center(
                  child: Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(angle: tilt, child: child),
                  ),
                ),
              ),
            );
          },
          child: const Gale(size: 92, mood: GaleMood.encouraging),
        ),
        Text(
          tr('Gently, sitting down is fine too. Stop if anything hurts.'),
          textAlign: TextAlign.center,
          style: Type.small.copyWith(color: context.c.muted),
        ),
        if (_c.isCompleted)
          SoftButton(
            tr('Again'),
            wide: false,
            onTap: () {
              _part = -1;
              unawaited(_c.forward(from: 0));
            },
          ),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v, this.c);
  final double v;
  final Palette c;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(4, 4, s.width - 8, s.height - 8);
    for (var i = 0; i < 4; i++) {
      final from = -math.pi / 2 + i * math.pi / 2 + .07;
      const len = math.pi / 2 - .14;
      canvas.drawArc(r, from, len, false, lineOf(c.line, 6));
      final f = (v * 4 - i).clamp(0.0, 1.0);
      if (f > 0) canvas.drawArc(r, from, len * f, false, lineOf(c.light, 6));
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v || old.c != c;
}

// -------------------------------------------------------------------- voice

class VoiceTool extends StatelessWidget {
  const VoiceTool({super.key, required this.path});
  final String? path;

  @override
  Widget build(BuildContext context) => !Media.exists(path)
      ? Empty(
          title: tr('No note from you yet'),
          body: tr(
            'On a calm day you can record one under Plan. For now, pick another way below.',
          ),
        )
      : Column(
          spacing: 18,
          children: [
            _Title(tr('You, on a clear day')),
            AudioLine(path: Media.resolve(path!).path, large: true),
            Text(
              tr('Plays out loud when you press it.'),
              style: Type.small.copyWith(color: context.c.muted),
            ),
          ],
        );
}

// ------------------------------------------------------------------ reasons

class ReasonsTool extends StatefulWidget {
  const ReasonsTool({super.key, required this.reasons});
  final List<Reason> reasons;
  @override
  State<ReasonsTool> createState() => _ReasonsToolState();
}

class _ReasonsToolState extends State<ReasonsTool> {
  final _pages = PageController(viewportFraction: .94);
  int _at = 0;

  @override
  void initState() {
    super.initState();
    if (widget.reasons.isNotEmpty) Feel.say('reasons');
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.reasons;
    if (list.isEmpty) {
      return Empty(
        title: tr('Why are you doing this?'),
        body: tr(
          'Say one reason out loud now, as small and real as you can. Later you can keep it under Plan.',
        ),
      );
    }
    return Column(
      spacing: 12,
      children: [
        SizedBox(
          height: 210,
          child: PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _at = i),
            children: [
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: ReasonCard(r),
                ),
            ],
          ),
        ),
        if (list.length > 1)
          Text(
            tr('{n} of {of}', {'n': _at + 1, 'of': list.length}),
            style: Type.label.copyWith(color: context.c.muted),
          ),
      ],
    );
  }
}

class ReasonCard extends StatelessWidget {
  const ReasonCard(this.reason, {super.key});
  final Reason reason;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final words = Text(
      reason.body,
      textAlign: TextAlign.center,
      style: Type.title.copyWith(
        fontSize: reason.body.length > 70 ? 19 : 24,
        color: reason.kind == ReasonKind.photo ? Colors.white : c.text,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: c.surface,
        child: switch (reason.kind) {
          ReasonKind.text => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: words,
            ),
          ),
          ReasonKind.audio => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 18,
              children: [
                if (reason.body.isNotEmpty) words,
                AudioLine(path: Media.resolve(reason.path!).path),
              ],
            ),
          ),
          ReasonKind.photo => Stack(
            fit: StackFit.expand,
            children: [
              Image.file(
                Media.resolve(reason.path!),
                fit: BoxFit.cover,
                cacheWidth: 1100,
                semanticLabel: reason.body.isEmpty
                    ? tr('A photo you chose')
                    : reason.body,
                errorBuilder: (_, _, _) =>
                    Center(child: Icon(Ic.image, size: 40, color: c.muted)),
              ),
              if (reason.body.isNotEmpty)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xB30B1722),
                    padding: const EdgeInsets.all(14),
                    child: words,
                  ),
                ),
            ],
          ),
        },
      ),
    );
  }
}

// --------------------------------------------------------------------- call

class CallTool extends StatelessWidget {
  const CallTool({super.key, required this.contact});
  final ({String name, String phone})? contact;

  @override
  Widget build(BuildContext context) {
    final who = contact;
    return Column(
      spacing: 14,
      children: [
        _Title(
          who == null || who.name.isEmpty
              ? tr('You don’t have to do this alone')
              : who.name,
        ),
        Text(
          who == null
              ? tr(
                  'Pick someone now. Only this one person is saved, on this phone.',
                )
              : tr('You could just say: “Talk to me for three minutes.”'),
          textAlign: TextAlign.center,
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 2),
        if (who == null)
          LampButton(
            tr('Choose someone'),
            icon: Ic.person,
            onTap: () async {
              final store = context.read<AppStore>();
              final p = await Native.pickContact();
              if (p != null && store.ready) await store.setContact(p);
            },
          )
        else ...[
          LampButton(
            tr('Call'),
            icon: Ic.call,
            onTap: () => unawaited(_open(context, 'tel', who.phone)),
          ),
          SoftButton(
            tr('Write a message'),
            onTap: () => unawaited(_open(context, 'sms', who.phone)),
          ),
        ],
      ],
    );
  }

  static Future<void> _open(
    BuildContext context,
    String scheme,
    String phone,
  ) async {
    final clean = phone.replaceAll(RegExp('[^0-9+*#]'), '');
    var ok = false;
    try {
      ok = await launchUrl(Uri(scheme: scheme, path: clean));
    } catch (_) {
      // Shown below.
    }
    if (!ok && context.mounted) {
      showToast(
        context,
        tr('This device can’t do that. The number is {phone}.', {
          'phone': phone,
        }),
      );
    }
  }
}
