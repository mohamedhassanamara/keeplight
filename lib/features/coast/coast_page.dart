import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../domain/timeline.dart';
import '../../store/app_store.dart';
import 'coast.dart';

/// The whole coast, with nothing in front of it, and every day it has had.
class CoastPage extends StatefulWidget {
  const CoastPage({super.key});
  @override
  State<CoastPage> createState() => _CoastPageState();
}

class _CoastPageState extends State<CoastPage> {
  List<CoastDay> _days = const [];
  Object? _made;

  /// Null is now; it stays now while the page is open.
  int? _at;
  Timer? _step;
  bool _bare = false;
  Duration? _pace;

  int get _last => _days.length - 1;
  int get _i => math.min(_at ?? _last, _last);
  bool get _playing => _step != null;

  @override
  void dispose() {
    _step?.cancel();
    super.dispose();
  }

  void _stop() {
    _step?.cancel();
    _step = null;
  }

  void _toggle() {
    if (_playing) return setState(_stop);
    setState(() {
      _pace = Motion.fade(context, Motion.base);
      if (_i == _last) _at = 0;
    });
    _next(const Duration(milliseconds: 900));
  }

  /// One day after another; longer where something came back.
  void _next(Duration wait) {
    _step = Timer(wait, () {
      if (!mounted) return;
      if (!TickerMode.valuesOf(context).enabled) return setState(_stop);
      final still = Motion.reduced(context);
      // About twelve seconds for the days, however many there are.
      final each = (12000 / _days.length).clamp(60.0, 420.0);
      final stride = math.max(1, (_days.length * 60 / 12000).round());
      var to = _i + 1;
      // With Reduce Motion it goes from one return to the next.
      while (to < _last &&
          _days[to].returned.isEmpty &&
          (still || to < _i + stride)) {
        to++;
      }
      to = math.min(to, _last);
      final news = _days[to].returned.isNotEmpty;
      setState(() {
        _pace = still
            ? Motion.quick
            : Duration(milliseconds: news ? 700 : each.round());
        _at = to == _last ? null : to;
        if (to == _last) _stop();
      });
      if (news) Feel.tap();
      if (to < _last) {
        _next(
          Duration(milliseconds: still ? 1800 : (news ? 1100 : each.round())),
        );
      }
    });
  }

  void _scrub(int i) {
    if (i == _i && !_playing) return;
    setState(() {
      _stop();
      _pace = Motion.fade(context, Motion.quick);
      _at = i >= _last ? null : math.max(0, i);
    });
  }

  /// What had come back by day [i].
  Set<Returned> _until(int i) => {
    for (final d in _days.take(i + 1)) ...d.returned,
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final made = (store.standing, store.returned.length);
    if (_made != made) {
      _made = made;
      _days = store.coastHistory();
    }
    final now = store.coast;
    final past = _at != null && _days.isNotEmpty;
    final day = _days.isEmpty ? null : _days[_i];
    final state = !past
        ? now
        : CoastState(
            days: day!.days,
            lanterns: day.lanterns,
            returned: _until(_i),
            mist: day.slip
                ? 1
                : _i > 0 && _days[_i - 1].slip
                ? .5
                : 0,
            coast: now.coast,
            house: now.house,
          );
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: context.c.ground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () => setState(() => _bare = !_bare),
            // Without the panel the shore moves down into its place.
            child: Glide(
              value: _bare ? .68 : .52,
              builder: (_, horizon, _) =>
                  CoastView(state: state, horizon: horizon, pace: _pace),
            ),
          ),
          _Fading(
            hidden: _bare,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, pad.top + 4, 12, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconTap(
                      Ic.close,
                      label: tr('Close'),
                      filled: true,
                      onTap: () => leave(context),
                    ),
                    const SosLamp(),
                  ],
                ),
              ),
            ),
          ),
          _Fading(
            hidden: _bare,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, pad.bottom + 12),
                child: _panel(context, day),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, CoastDay? day) {
    final muted = Type.small.copyWith(color: context.c.muted);
    if (day == null || _days.length < 2) {
      return Panel(
        child: Text(
          tr(
            'Your coast today. From tomorrow on you can look back at each day here.',
          ),
          style: Type.body,
        ),
      );
    }
    final came = day.returned.map((r) => r.label).join(', ');
    final counts = [
      trn(day.days, '{n} smoke-free day', '{n} smoke-free days'),
      trn(day.lanterns, '{n} lantern', '{n} lanterns'),
    ].join(' · ');
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _i == _last ? tr('Today') : longDate(day.at - 1),
                      style: Type.heading,
                    ),
                    Text(counts, style: muted),
                  ],
                ),
              ),
              IconTap(
                _playing ? Ic.pause : Ic.play,
                label: _playing ? tr('Pause') : tr('Play from the first day'),
                onTap: _toggle,
              ),
            ],
          ),
          const SizedBox(height: 4),
          _Timeline(days: _days, at: _i, onPick: _scrub),
          const SizedBox(height: 4),
          // Always two lines high, so the panel stands still while it plays.
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.textScalerOf(context).scale(42),
            ),
            child: Swap(
              resize: false,
              alignment: AlignmentDirectional.topStart.resolve(
                Directionality.of(context),
              ),
              child: Text(
                came.isNotEmpty
                    ? tr('Back on the coast: {things}', {'things': came})
                    : day.slip && _i < _last
                    ? tr('A misty day. It cleared again.')
                    : tr('Each dot is something that came back.'),
                key: ValueKey(came.isNotEmpty ? came : day.slip && _i < _last),
                style: came.isNotEmpty ? Type.small : muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fading extends StatelessWidget {
  const _Fading({required this.hidden, required this.child});
  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: AnimatedOpacity(
      // Still there for a screen reader, which cannot tap the picture.
      alwaysIncludeSemantics: true,
      opacity: hidden ? 0 : 1,
      duration: Motion.fade(context, Motion.base),
      child: child,
    ),
  );
}

/// The days as a line to drag along, with a dot where something came back.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.days, required this.at, required this.onPick});
  final List<CoastDay> days;
  final int at;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final last = days.length - 1;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // A week at a time for a screen reader on a long journey.
    final hop = last > 60 ? 7 : 1;
    String name(int i) =>
        i >= last ? tr('Today') : longDate(days[math.max(0, i)].at - 1);
    return Semantics(
      container: true,
      slider: true,
      label: tr('Day'),
      value: name(at),
      increasedValue: name(math.min(last, at + hop)),
      decreasedValue: name(at - hop),
      onIncrease: at < last ? () => onPick(math.min(last, at + hop)) : null,
      onDecrease: at > 0 ? () => onPick(math.max(0, at - hop)) : null,
      child: LayoutBuilder(
        builder: (context, box) {
          void pick(Offset p) {
            var f = (p.dx - _Line.inset) / (box.maxWidth - 2 * _Line.inset);
            if (rtl) f = 1 - f;
            onPick((f.clamp(0.0, 1.0) * last).round());
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: (d) => pick(d.localPosition),
            onHorizontalDragUpdate: (d) => pick(d.localPosition),
            child: Transform.flip(
              flipX: rtl,
              child: CustomPaint(
                size: Size(box.maxWidth, 48),
                painter: _Line(days, at, context.c),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Line extends CustomPainter {
  _Line(this.days, this.at, this.c);
  final List<CoastDay> days;
  final int at;
  final Palette c;
  static const inset = 10.0;

  @override
  void paint(Canvas canvas, Size s) {
    final last = days.length - 1;
    final w = s.width - 2 * inset;
    double x(int i) => inset + w * i / last;
    final y = s.height / 2;
    canvas
      ..drawLine(Offset(inset, y), Offset(inset + w, y), lineOf(c.line, 4))
      ..drawLine(Offset(inset, y), Offset(x(at), y), lineOf(c.light, 4));
    var free = 0.0;
    for (final (i, d) in days.indexed) {
      if (d.returned.isEmpty || x(i) < free) continue;
      free = x(i) + 11; // on a long line, neighbours share a dot
      canvas
        ..drawCircle(Offset(x(i), y), 6, fillOf(c.surface))
        ..drawCircle(Offset(x(i), y), 4, fillOf(i <= at ? c.light : c.muted));
    }
    canvas
      ..drawCircle(Offset(x(at), y), 12, fillOf(c.surface))
      ..drawCircle(Offset(x(at), y), 10, fillOf(c.text));
  }

  @override
  bool shouldRepaint(_Line old) =>
      old.at != at || old.days != days || old.c != c;
}
