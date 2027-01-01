import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../debug/demo.dart';
import '../../domain/game.dart';
import '../../domain/sos.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';
import '../coast/coast.dart';
import '../companion/gale.dart';
import '../plan/recorder.dart' show clock;
import 'play.dart';
import 'tools.dart';

enum _Stage { ride, ask, smoked, done }

/// Three minutes on the watch. Works at once, also before the data is open
/// and before onboarding.
class SosScreen extends StatefulWidget {
  const SosScreen({super.key, this.practice = false});

  /// A calm try-out: nothing is asked or logged.
  final bool practice;

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> with TickerProviderStateMixin {
  final _weather = ValueNotifier(const Weather(storm: .3, lamp: 0));
  final _ms = ValueNotifier(0);
  final _breath = ValueNotifier(breathAt(0));
  final _sparks = Sparks();
  late final Ticker _ticker = createTicker(_frame);
  late final _finale = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4400),
  )..addListener(_finaleBeats);

  late final int _sessionStart = _wall;
  late int _roundStart = _wall - _head;
  int _round = 0;
  _Stage _stage = _Stage.ride;
  late SosTool _tool =
      SosTool.fromId(Demo.option('tool') as String?) ?? SosTool.breathe;
  late int _toolSince = _wall;
  final _used = <SosTool, int>{};
  final _rounds = <Round>[];
  final _spoken = <String>{};
  int _phase = -1;
  String? _caption;
  bool _holding = false;
  double _turn = 0;

  /// The way the last tab came in: 1 from the end, -1 from the start.
  int _way = 1;
  double _dragged = 0;
  bool _dragging = false;
  bool _busy = false;
  CravingEvent? _event;
  int _lanterns = 0;
  double _calm = 0; // how far a round without a finale has faded out
  Duration _last = Duration.zero;

  static int get _wall => DateTime.now().millisecondsSinceEpoch;

  /// Demo screenshots can start in the middle.
  static int get _head => ((Demo.option('at') as num? ?? 0) * 1000).round();

  @override
  void initState() {
    super.initState();
    unawaited(_ticker.start());
    unawaited(WakelockPlus.enable().catchError((_) {}));
    unawaited(Feel.prepare());
    Feel.medium();
    if (Demo.option('stage') == 'ask') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _finale.dispose();
    Feel.hush();
    Feel.wind(0);
    Feel.stopTouch();
    unawaited(WakelockPlus.disable().catchError((_) {}));
    super.dispose();
  }

  // ------------------------------------------------------------- the clock

  void _frame(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    final ms = _wall - _roundStart;
    final breath = breathAt(ms);
    _ms.value = ms;
    _breath.value = breath;
    _sparks.step(dt);
    switch (_stage) {
      case _Stage.ride:
        final storm = stormAt(ms, round: _round);
        _weather.value = Weather(
          storm: storm,
          lamp: _tool == SosTool.breathe
              ? .12 + .88 * breath.level
              : .42 + .14 * breath.level,
          turn: _turn,
        );
        _beat(ms, breath);
        if (ms >= roundMs) _ask();
      case _Stage.ask:
        _weather.value = Weather(
          storm: math.max(.2, _weather.value.storm - dt * .05),
          lamp: .4 + .1 * breath.level,
        );
      case _Stage.smoked:
        _calm = math.min(1, _calm + dt / 3);
        _weather.value = Weather(storm: .22 * (1 - _calm), lamp: .5);
      case _Stage.done:
        break; // the finale draws
    }
  }

  /// Haptics and voice on the same clock as the light.
  void _beat(int ms, Breath b) {
    final phase = b.cycle * 2 + (b.inhale ? 0 : 1);
    if (phase != _phase) {
      _phase = phase;
      if (_tool == SosTool.breathe) {
        final force = _holding ? .9 : .45;
        b.inhale
            ? Feel.swell(inhaleMs - 150, .1 * force, force)
            : Feel.swell(exhaleMs - 900, force * .7, .02);
        if (!widget.practice || b.cycle < 3) {
          final clip = switch ((b.cycle, b.inhale)) {
            (0, true) when _round == 0 => 'open',
            (0 || 1, true) => 'in1',
            (0 || 1, false) => 'out1',
            (2 || 3, true) => 'in2',
            (2 || 3, false) => 'out2',
            _ => null,
          };
          if (clip != null) Feel.say(clip);
        }
      }
      Feel.wind(stormAt(ms, round: _round));
    }
    if (widget.practice) return;
    for (final (at, clip) in const [
      (45000, 'rising'),
      (75000, 'peak'),
      (125000, 'easing'),
    ]) {
      if (ms < at || ms > at + 2000 || !_spoken.add('$_round$clip')) continue;
      _caption = clip;
      if (_tool == SosTool.breathe) Feel.say(clip);
      setState(() {});
      Timer(const Duration(seconds: 9), () {
        if (mounted && _caption == clip) setState(() => _caption = null);
      });
    }
  }

  // ----------------------------------------------------------------- moves

  /// Breathing works at once, so it starts and stays first; then what tends
  /// to help this person.
  List<SosTool> _tabs(AppStore store) => [
    SosTool.breathe,
    ...toolOrder(store.toolUses).where(
      (t) =>
          t != SosTool.breathe &&
          // An empty page is no help now; choosing someone to call still is.
          (t == SosTool.call || _usable(store, t)),
    ),
  ];

  /// To the next tab or the one before; after the last comes the first.
  void _swipe(int by) {
    final tabs = _tabs(context.read<AppStore>());
    final i = (tabs.indexOf(_tool) + by) % tabs.length;
    Feel.light();
    _pick(tabs[i], way: by);
  }

  void _dragEnd(DragEndDetails d) {
    if (!_dragging) return;
    final v = d.primaryVelocity ?? 0;
    final far = _dragged.abs() > 64 || v.abs() > 420;
    final left = (v.abs() > 420 ? v : _dragged) < 0;
    setState(() {
      _dragging = false;
      _dragged = 0;
    });
    if (!far) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _swipe(left == rtl ? -1 : 1);
  }

  void _pick(SosTool t, {int? way}) {
    if (t == _tool) return;
    final tabs = _tabs(context.read<AppStore>());
    _way = way ?? (tabs.indexOf(t) > tabs.indexOf(_tool) ? 1 : -1);
    _count();
    Feel.hush();
    Feel.stopTouch();
    setState(() {
      _tool = t;
      _holding = false;
      _phase = -1;
    });
  }

  /// Notes how long the tool in hand was used.
  void _count() {
    _used[_tool] = (_used[_tool] ?? 0) + _wall - _toolSince;
    _toolSince = _wall;
  }

  void _ask() {
    if (_stage != _Stage.ride) return;
    if (widget.practice) {
      unawaited(_endPractice());
      return;
    }
    _count();
    Feel.stopTouch();
    Feel.say('asking');
    Feel.light();
    setState(() {
      _stage = _Stage.ask;
      _caption = null;
      _holding = false;
    });
  }

  Future<void> _endPractice() async {
    await context.read<AppStore>().practised();
    if (!mounted) return;
    feelDone();
    showToast(
      context,
      tr('That is all there is to it. The lamp knows you now.'),
    );
    leave(context);
  }

  void _close() {
    if (widget.practice) {
      _wall - _sessionStart > 25000
          ? unawaited(_endPractice())
          : leave(context);
    } else if (_stage == _Stage.ride && _wall - _sessionStart > 40000) {
      _ask(); // one honest question before going
    } else {
      leave(context);
    }
  }

  void _closeRound(Outcome o) {
    _rounds.addAll([
      for (final e in _used.entries)
        if (e.value >= 5000)
          (tool: e.key, seconds: e.value ~/ 1000, outcome: o),
    ]);
    if (_rounds.isEmpty) _rounds.add((tool: _tool, seconds: 5, outcome: o));
    _used.clear();
  }

  Future<void> _answer(Outcome o) async {
    if (_busy) return;
    final store = context.read<AppStore>();
    _closeRound(o);
    if (o == Outcome.strong) {
      _again(store);
      return;
    }
    if (o == Outcome.smoked) {
      Feel.wind(0);
      Feel.say('smoked');
      setState(() => _stage = _Stage.smoked);
      if (store.ready) {
        await store.finishSession(rounds: _rounds, startedAt: _sessionStart);
      }
      return;
    }
    _busy = true;
    Feel.hush();
    // The new lantern waits in the lamp until it falls.
    _weather.value = Weather(
      storm: _weather.value.storm,
      lamp: _weather.value.lamp,
      lanternFall: 0,
    );
    _finaleStorm = math.max(.45, _weather.value.storm);
    setState(() {
      _stage = _Stage.done;
      _lanterns = store.lanterns + 1;
    });
    _finale.duration = Motion.reduced(context)
        ? const Duration(milliseconds: 900)
        : const Duration(milliseconds: 4400);
    _beats = 0;
    _settled = false;
    Feel.wind(0);
    Feel.play(Sfx.storm);
    unawaited(
      _finale.forward(from: 0).whenComplete(() async {
        // A breath to look at the shore before anything is asked.
        await Future<void>.delayed(const Duration(milliseconds: 1300));
        if (mounted) setState(() => _settled = true);
      }),
    );
    if (store.ready) {
      _event = await store.finishSession(
        rounds: _rounds,
        startedAt: _sessionStart,
      );
    }
    _busy = false;
    if (mounted) setState(() {});
  }

  /// Another round, starting with something that was not tried yet.
  void _again(AppStore store) {
    final tried = {for (final r in _rounds) r.tool};
    final open = toolOrder(store.toolUses)
        .where((t) => !tried.contains(t) && _usable(store, t));
    Feel.say('again');
    setState(() {
      _round++;
      _roundStart = _wall;
      _stage = _Stage.ride;
      _tool = open.firstOrNull ?? SosTool.breathe;
      _toolSince = _wall;
      _phase = -1;
      _caption = 'again';
    });
    Timer(const Duration(seconds: 6), () {
      if (mounted && _caption == 'again') setState(() => _caption = null);
    });
  }

  static bool _usable(AppStore s, SosTool t) => switch (t) {
    SosTool.voice => s.settings.voiceNotePath != null,
    SosTool.reasons => s.reasons.isNotEmpty,
    SosTool.call => s.contact != null,
    _ => true,
  };

  // ------------------------------------------ signature moment: storm breaks

  double _finaleStorm = .5;
  int _beats = 0;

  /// The scene has had its moment; now the optional questions may come.
  bool _settled = false;

  void _finaleBeats() {
    final v = _finale.value;
    double part(double a, double b) => ramp(v, a, b);
    // The lamp draws in, then opens wide, then settles.
    final lamp = v < .21
        ? lerp(.4, .06, part(0, .19))
        : lerp(lerp(.06, 1, part(.21, .4)), .55, part(.62, 1));
    _weather.value = Weather(
      storm: _finaleStorm * (1 - part(.3, .62)),
      lamp: lamp,
      part: part(.21, .58),
      lanternFall: part(.6, .86),
    );
    if (v > .21 && _beats == 0) {
      _beats = 1;
      Feel.medium();
      final size = context.size!;
      _sparks.burst(
        _lampAt(size),
        70,
        const [Color(0xFFFFC55C), Color(0xFFFFE9B5), Color(0xFFFFF6DE)],
        speed: 230,
        up: 30,
        life: 2.4,
        size: 8,
      );
      Feel.say(_rounds.last.outcome == Outcome.passed ? 'passed' : 'weaker');
    }
    if (v > .86 && _beats == 1) {
      _beats = 2;
      final size = context.size!;
      _sparks.burst(
        CoastView.newestLanternIn(size, _horizon(size), _lanterns, _zoom, 0),
        26,
        const [Color(0xFFFFC55C), Color(0xFFFFF0CB)],
        speed: 90,
        up: 60,
        life: 1.5,
        size: 5,
      );
      Feel.settle();
      Feel.play(Sfx.lantern);
    }
  }

  // ----------------------------------------------------------------- layout

  /// 0 close to the lamp, 1 far enough back to see the whole shore.
  double get _back => _stage == _Stage.done
      ? Motion.change.transform(ramp(_finale.value, .33, .62))
      : 0;
  double get _zoom => lerp(1.3, 1, _back);
  double _horizon(Size s) {
    final close = (s.height * .25 + 168 * s.width / 390 * 1.3) / s.height;
    return lerp(close, .5, _back);
  }

  Offset _lampAt(Size s) => CoastView.lampIn(s, _horizon(s), _zoom, 1 - _back);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.c;
    return PopScope(
      canPop: _stage != _Stage.ride || widget.practice,
      onPopInvokedWithResult: (did, _) {
        if (!did) _close();
      },
      child: Scaffold(
        backgroundColor: c.ground,
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final page = Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _finale,
                    builder: (_, _) => CoastView(
                      state: store.ready ? store.coast : const CoastState(),
                      horizon: _horizon(size),
                      zoom: _zoom,
                      center: 1 - _back,
                      weather: _weather,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _SparkPainter(_sparks, _ms)),
                  ),
                ),
                _top(size),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _panel(context, store, size),
                ),
              ],
            );
            if (_stage != _Stage.ride) return page;
            // The tabs can be swiped anywhere, except where the finger plays
            // and while it holds on.
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              onHorizontalDragStart: (_) => _dragging = !_holding,
              onHorizontalDragUpdate: (d) {
                if (_dragging) setState(() => _dragged += d.delta.dx);
              },
              onHorizontalDragEnd: _dragEnd,
              onHorizontalDragCancel: () => setState(() {
                _dragging = false;
                _dragged = 0;
              }),
              child: page,
            );
          },
        ),
      ),
    );
  }

  Widget _top(Size size) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          IconTap(Ic.close, label: tr('Close'), filled: true, onTap: _close),
          Expanded(
            child: AnimatedOpacity(
              duration: Motion.slow,
              opacity: _stage == _Stage.ride ? 1 : 0,
              child: StormLine(ms: _ms, round: _round),
            ),
          ),
          IconTap(
            Feel.voice ? Ic.sound : Ic.soundOff,
            label: Feel.voice
                ? tr('Turn the voice off')
                : tr('Turn the voice on'),
            filled: true,
            onTap: () {
              final on = !Feel.voice;
              if (!on) Feel.hush();
              Feel.voice = on;
              setState(() {});
              final store = context.read<AppStore>();
              if (store.ready) unawaited(store.setFlag('voice', on: on));
            },
          ),
        ],
      ),
    ),
  );

  Widget _panel(BuildContext context, AppStore store, Size size) {
    final c = context.c;
    final pad = MediaQuery.paddingOf(context).bottom;
    final body = switch (_stage) {
      _Stage.ride => _ride(store),
      _Stage.ask => _question(),
      _Stage.smoked => _smoked(context),
      _Stage.done => _done(context, store),
    };
    final gale = store.flag('gale');
    final caption = _stage == _Stage.ride && _caption != null
        ? Content.line(_caption!)
        : '';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: c.ground,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Corner.sheet),
            ),
          ),
          padding: EdgeInsets.only(bottom: pad + 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * .62),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      size.height < 640 ? 14 : 26,
                      24,
                      12,
                    ),
                    child: Swap(
                      child: KeyedSubtree(
                        key: ValueKey((_stage, _tool, _round, _settled)),
                        child: _stage == _Stage.ride
                            ? _ComeIn(
                                way: _way,
                                child: _Pulled(
                                  by: _dragged,
                                  held: _dragging,
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: body,
                                  ),
                                ),
                              )
                            : SizedBox(width: double.infinity, child: body),
                      ),
                    ),
                  ),
                ),
                if (_stage == _Stage.done && _settled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                    child: LampButton(tr('Done'), onTap: () => leave(context)),
                  ),
                if (_stage == _Stage.ride) ...[
                  ToolBar(
                    records: toolRecords(store.toolUses),
                    order: _tabs(store),
                    selected: _tool,
                    onPick: _pick,
                  ),
                ],
              ],
            ),
          ),
        ),
        // Said above the panel: what the finger plays with must not move.
        PositionedDirectional(
          start: gale ? 92 : 18,
          end: 18,
          top: -12,
          child: FractionalTranslation(
            translation: const Offset(0, -1),
            child: IgnorePointer(child: _Said(caption)),
          ),
        ),
        if (gale)
          PositionedDirectional(
            start: 18,
            top: -58,
            child: IgnorePointer(
              child: Gale(
                size: 68,
                mood: switch (_stage) {
                  _Stage.ride => GaleMood.focused,
                  _Stage.ask => GaleMood.curious,
                  _Stage.smoked => GaleMood.encouraging,
                  _Stage.done => GaleMood.proud,
                },
                outfit: store.equipped(ShopSlot.outfit),
                breath: _stage == _Stage.ride
                    ? () => _breath.value.level
                    : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget _ride(AppStore store) => switch (_tool) {
    SosTool.breathe => BreatheTool(
      breath: _breath,
      holding: _holding,
      onHold: (v) => setState(() => _holding = v),
    ),
    SosTool.notice => const NoticeTool(),
    SosTool.focus => const FlagGame(),
    SosTool.lanterns => const RowGame(),
    SosTool.bubbles => const BubbleTool(),
    SosTool.sand => const SandTool(),
    SosTool.glass => const GlassTool(),
    SosTool.stars => const StarsTool(),
    SosTool.stones => const StonesTool(),
    SosTool.turn => TurnTool(onTurn: (a) => _turn = a),
    SosTool.pairs => const PairsTool(),
    SosTool.move => MoveTool(breath: _breath),
    SosTool.voice => VoiceTool(path: store.settings.voiceNotePath),
    SosTool.reasons => ReasonsTool(reasons: store.reasons),
    SosTool.call => CallTool(contact: store.contact),
  };

  Widget _question() => Column(
    spacing: 10,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          tr('How is it now?'),
          style: Type.title,
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 4),
      for (final o in Outcome.values)
        SoftButton(o.label, onTap: () => unawaited(_answer(o))),
      TextAction(
        tr('One more minute'),
        onTap: () => setState(() {
          _roundStart = _wall - roundMs + 60000;
          _stage = _Stage.ride;
          _toolSince = _wall;
          _phase = -1;
        }),
      ),
    ],
  );

  Widget _smoked(BuildContext context) => Column(
    spacing: 14,
    children: [
      Text(
        tr('Thank you for telling me.'),
        style: Type.title,
        textAlign: TextAlign.center,
      ),
      Text(
        tr(
          'The light is still on, and everything you built is still here. One minute now can make the next time easier.',
        ),
        textAlign: TextAlign.center,
        style: Type.body.copyWith(color: context.c.muted),
      ),
      const SizedBox(height: 4),
      LampButton(
        tr('Look at it for a minute'),
        onTap: () => context.pushReplacement('/slip?sos=1'),
      ),
      TextAction(
        tr('Not now, just note it'),
        onTap: () async {
          final store = context.read<AppStore>();
          await store.logEvent(
            CravingEvent(
              type: EventType.slip,
              at: _wall,
              cigarettes: 1,
              source: EventSource.sos,
              outcome: Outcome.smoked,
            ),
          );
          if (context.mounted) leave(context);
        },
      ),
    ],
  );

  String get _lanternText => trn(
    _lanterns,
    'Your first lantern is on the shore.',
    'Lantern {n} is on the shore.',
  );

  Widget _done(BuildContext context, AppStore store) {
    final c = context.c;
    final last = _rounds.isEmpty ? Outcome.passed : _rounds.last.outcome;
    final e = _event;
    Future<void> save(CravingEvent next) async {
      setState(() => _event = next);
      Feel.play(Sfx.soft);
      await store.updateEvent(
        next,
        reflected: next.trigger != null && next.intensity != null,
      );
    }

    if (!_settled) {
      return AnimatedBuilder(
        animation: _finale,
        builder: (_, _) => Column(
          spacing: 8,
          children: [
            Opacity(
              opacity: ramp(_finale.value, .3, .46),
              child: Text(
                last == Outcome.passed
                    ? tr('It passed. You stayed.')
                    : tr('Weaker is good. You stayed with it.'),
                textAlign: TextAlign.center,
                style: Type.title,
              ),
            ),
            Opacity(
              opacity: ramp(_finale.value, .84, .96),
              child: Text(
                _lanternText,
                textAlign: TextAlign.center,
                style: Type.body.copyWith(color: c.lightText),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      spacing: 14,
      children: [
        Text(
          last == Outcome.passed
              ? tr('It passed. You stayed.')
              : tr('Weaker is good. You stayed with it.'),
          textAlign: TextAlign.center,
          style: Type.title,
        ),
        Text(
          _lanternText,
          textAlign: TextAlign.center,
          style: Type.body.copyWith(color: c.lightText),
        ),
        if (e != null) ...[
          const HairLine(),
          Text(
            tr('If you like: what set it off?'),
            style: Type.strong,
            textAlign: TextAlign.center,
          ),
          Choices(
            values: Trigger.values,
            label: (t) => t.label,
            icon: (t) => t.icon,
            selected: e.trigger,
            center: true,
            onPick: (t) => unawaited(save(e.copyWith(trigger: t))),
          ),
          Text(tr('How strong was it?'), style: Type.strong),
          StrengthPicker(
            value: e.intensity,
            onPick: (i) => unawaited(save(e.copyWith(intensity: i))),
          ),
        ],
      ],
    );
  }
}

/// A line about the storm, next to Gale.
class _Said extends StatelessWidget {
  const _Said(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.bottomStart,
    heightFactor: 1,
    child: Swap(
      resize: false,
      alignment: Alignment.bottomCenter,
      child: text.isEmpty
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(text),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.c.surface,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(18),
                  topEnd: Radius.circular(18),
                  bottomEnd: Radius.circular(18),
                  bottomStart: Radius.circular(4),
                ),
              ),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Semantics(
                  liveRegion: true,
                  child: Text(text, style: Type.small),
                ),
              ),
            ),
    ),
  );
}

/// A tab slides in from the side it was called from.
class _ComeIn extends StatelessWidget {
  const _ComeIn({required this.way, required this.child});
  final int way;
  final Widget child;

  @override
  Widget build(BuildContext context) => Glide(
    from: 1,
    value: 0,
    duration: Motion.base,
    curve: Motion.enter,
    child: child,
    builder: (context, v, child) => FractionalTranslation(
      translation: Offset(
        Directionality.of(context) == TextDirection.rtl
            ? -way * v * .5
            : way * v * .5,
        0,
      ),
      child: child,
    ),
  );
}

/// Follows the finger a little, and springs back when it lets go.
class _Pulled extends StatelessWidget {
  const _Pulled({required this.by, required this.held, required this.child});
  final double by;
  final bool held;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: by * .6),
    duration: held ? Duration.zero : Motion.of(context, Motion.base),
    curve: Motion.settle,
    child: child,
    builder: (_, x, child) =>
        Transform.translate(offset: Offset(x, 0), child: child),
  );
}

/// One to five, as growing waves with numbers.
class StrengthPicker extends StatelessWidget {
  const StrengthPicker({super.key, required this.value, required this.onPick});
  final int? value;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      spacing: 8,
      children: [
        for (var i = 1; i <= 5; i++)
          Expanded(
            child: Press(
              label: tr('{n} of 5', {'n': i}),
              selected: value == i,
              onTap: () => onPick(i),
              child: AnimatedContainer(
                duration: Motion.quick,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: value != null && i <= value! ? c.light : c.raised,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '$i',
                  style: Type.heading.copyWith(
                    color: value != null && i <= value! ? c.onLight : c.text,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The storm as a timer: it rises, peaks and falls, and a light travels along.
class StormLine extends StatelessWidget {
  const StormLine({super.key, required this.ms, required this.round});
  final ValueNotifier<int> ms;
  final int round;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 14, 6),
    decoration: ShapeDecoration(
      color: context.c.surface,
      shape: const StadiumBorder(),
    ),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: CustomPaint(
            size: const Size(double.infinity, 34),
            painter: _StormPainter(ms, round, context.c),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: ms,
          builder: (_, v, _) {
            final left = math.max(0, (roundMs - v) / 1000).ceil();
            return Semantics(
              label: tr('{time} left in this round', {'time': clock(left)}),
              excludeSemantics: true,
              child: Text(clock(left), style: Type.label),
            );
          },
        ),
      ],
    ),
  );
}

class _StormPainter extends CustomPainter {
  _StormPainter(this.ms, this.round, this.c) : super(repaint: ms);
  final ValueNotifier<int> ms;
  final int round;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final now = (ms.value / roundMs).clamp(0.0, 1.0);
    Offset at(double t) => Offset(
      size.width * t,
      size.height -
          4 -
          (size.height - 10) * stormAt((t * roundMs).round(), round: round),
    );
    Path upTo(double end) {
      final p = Path()..moveTo(at(0).dx, at(0).dy);
      for (var t = .02; t < end; t += .02) {
        p.lineTo(at(t).dx, at(t).dy);
      }
      return p..lineTo(at(end).dx, at(end).dy);
    }

    canvas
      ..drawPath(upTo(1), lineOf(c.line, 3))
      ..drawPath(upTo(now), lineOf(c.storm, 3))
      ..drawCircle(at(now), 9, fillOf(c.light.withValues(alpha: .3)))
      ..drawCircle(at(now), 5, fillOf(c.light));
  }

  @override
  bool shouldRepaint(_StormPainter old) => old.round != round || old.c != c;
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.sparks, Listenable clock) : super(repaint: clock);
  final Sparks sparks;
  @override
  void paint(Canvas canvas, Size size) => sparks.paint(canvas);
  @override
  bool shouldRepaint(_SparkPainter old) => false;
}
