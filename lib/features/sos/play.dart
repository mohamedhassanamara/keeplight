import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../domain/sos.dart';
import '../coast/returned.dart';

/// Small things for the hands during a craving. None can be lost, none keeps
/// a score that matters, and each uses another movement.

/// A title, the thing itself, and a quiet line below.
class _Play extends StatelessWidget {
  const _Play({
    required this.title,
    required this.child,
    this.note,
    this.action,
  });
  final String title;
  final Widget child;
  final String? note;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(title, textAlign: TextAlign.center, style: Type.strong),
      ),
      child,
      if (note case final note?)
        Semantics(
          liveRegion: true,
          child: Text(
            note,
            textAlign: TextAlign.center,
            style: Type.small.copyWith(color: context.c.muted),
          ),
        ),
      ?action,
    ],
  );
}

/// Where the finger plays. It takes every touch at once, so neither the page
/// nor the tabs move along.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.painter,
    required this.label,
    required this.onTap,
    this.hint,
    this.onDown,
    this.onMove,
    this.onUp,
  });
  final CustomPainter painter;
  final String label;
  final String? hint;

  /// The same thing in one step, for a screen reader.
  final VoidCallback onTap;
  final void Function(PointerDownEvent e, Size size)? onDown;
  final void Function(PointerMoveEvent e, Size size)? onMove;
  final void Function(PointerEvent e, Size size)? onUp;

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * .28).clamp(
      150.0,
      244.0,
    );
    return Semantics(
      container: true,
      button: true,
      label: label,
      hint: hint,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, height);
          return RawGestureDetector(
            excludeFromSemantics: true,
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => onDown?.call(e, size),
              onPointerMove: (e) => onMove?.call(e, size),
              onPointerUp: (e) => onUp?.call(e, size),
              onPointerCancel: (e) => onUp?.call(e, size),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: RepaintBoundary(
                  child: CustomPaint(size: size, painter: painter),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Seconds for a game, and a repaint for its painter.
mixin _Live<T extends StatefulWidget> on State<T>, TickerProvider {
  final tick = ValueNotifier(0);
  double time = 0;

  /// Reduce Motion: only what the finger does moves.
  bool still = false;

  /// For water, foam and mist that move by themselves.
  double get drift => still ? 0 : time;
  Duration _last = Duration.zero;
  late final Ticker _ticker;

  void step(double dt) {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still = Motion.reduced(context);
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
      _last = now;
      time += dt;
      step(dt);
      tick.value++;
    });
    unawaited(_ticker.start());
  }

  @override
  void dispose() {
    _ticker.dispose();
    tick.dispose();
    super.dispose();
  }
}

// ------------------------------------------------------------------ bubbles

/// Foam to pop, one by one or with a whole stroke.
class BubbleTool extends StatefulWidget {
  const BubbleTool({super.key});
  @override
  State<BubbleTool> createState() => _BubbleToolState();
}

class _Bubble {
  _Bubble(this.at, this.r, this.born);

  /// In parts of the surface's width and height.
  final Offset at;
  final double r, born;
  double? popped;
}

class _BubbleToolState extends State<BubbleTool>
    with SingleTickerProviderStateMixin, _Live {
  static const _rows = 5, _cols = 7;
  List<_Bubble> _all = [];
  int _sheets = 0;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    _waiting = false;
    _all = [
      for (var y = 0; y < _rows; y++)
        for (var x = 0; x < _cols - y % 2; x++)
          _Bubble(
            Offset((x + .5 + (y % 2) * .5) / _cols, (y + .5) / _rows),
            .8 + .2 * noise(y * _cols + x, _sheets),
            time + .25 * noise(y * _cols + x, 3),
          ),
    ];
  }

  void _pop(_Bubble b) {
    if (b.popped != null || _waiting) return;
    b.popped = time;
    Feel.light();
    Feel.play(Sfx.tap, volume: .5);
    if (_all.any((b) => b.popped == null)) return;
    _waiting = true;
    _sheets++;
    Feel.settle();
    setState(() {});
    Timer(const Duration(milliseconds: 800), () {
      if (mounted) _fill();
    });
  }

  void _touch(Offset p, Size s) {
    final reach = s.width / _cols * .52;
    for (final b in _all) {
      final at = Offset(b.at.dx * s.width, b.at.dy * s.height);
      if (b.popped == null && (at - p).distance < reach) _pop(b);
    }
  }

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Pop the foam'),
    note: _sheets == 0
        ? tr('One by one, or all in one stroke.')
        : tr('A new wave brings more.'),
    child: _Surface(
      label: tr('Foam'),
      hint: tr('Double tap to pop a bubble'),
      onTap: () {
        final left = _all.where((b) => b.popped == null).firstOrNull;
        if (left != null) _pop(left);
      },
      onDown: (e, s) => _touch(e.localPosition, s),
      onMove: (e, s) {
        // A quick stroke skips pixels, not bubbles.
        final n = (e.localDelta.distance / 14).ceil();
        for (var i = n - 1; i >= 0; i--) {
          _touch(e.localPosition - e.localDelta * (i / n), s);
        }
      },
      painter: _BubblePainter(this),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.s) : super(repaint: s.tick);
  final _BubbleToolState s;

  @override
  void paint(Canvas c, Size size) {
    _water(c, size);
    final full = math.min(size.width / 7, size.height / 4.6) * .5;
    for (final (i, b) in s._all.indexed) {
      final sway = Offset(
        math.sin(s.drift * 1.3 + i) * 1.4,
        math.cos(s.drift * 1.1 + i * 2) * 1.4,
      );
      final at = Offset(b.at.dx * size.width, b.at.dy * size.height) + sway;
      final r = full * b.r * ramp(s.time, b.born, b.born + .35);
      final gone = b.popped == null ? 0.0 : (s.time - b.popped!) / .32;
      if (gone >= 1) continue;
      if (b.popped != null) {
        final a = 1 - gone;
        c.drawCircle(
          at,
          r * (1 + .35 * gone),
          lineOf(Color.fromRGBO(255, 255, 255, .8 * a), 2 * a),
        );
        for (var k = 0; k < 6; k++) {
          final d = Offset.fromDirection(k * math.pi / 3 + i);
          c.drawCircle(
            at + d * r * (1 + .7 * gone),
            2.2 * a,
            fillOf(Color.fromRGBO(255, 255, 255, a)),
          );
        }
        continue;
      }
      c
        ..drawCircle(at, r, fillOf(const Color(0x47DDF4FF)))
        ..drawCircle(at, r - 1, lineOf(const Color(0xB3F2FBFF), 1.8))
        ..drawArc(
          Rect.fromCircle(center: at, radius: r * .66),
          math.pi * 1.08,
          .9,
          false,
          lineOf(const Color(0xF0FFFFFF), 2.6),
        );
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.s != s;
}

void _water(Canvas c, Size s) => c.drawRect(
  Offset.zero & s,
  Paint()
    ..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), const [
      Color(0xFF2F7F93),
      Color(0xFF1C5470),
    ]),
);

// --------------------------------------------------------------------- sand

/// Draw or write in wet sand. A wave smooths it out again.
class SandTool extends StatefulWidget {
  const SandTool({super.key});
  @override
  State<SandTool> createState() => _SandToolState();
}

class _SandToolState extends State<SandTool>
    with SingleTickerProviderStateMixin, _Live {
  final _lines = <Path>[];
  final _open = <int, (Path, Offset)>{};
  double? _wave; // 0..1 while it comes and goes
  double _drawn = 0;

  void _send() {
    if (_wave != null) return;
    _wave = 0;
    Feel.swell(1300, .05, .5);
    Feel.play(Sfx.storm, volume: .35);
  }

  @override
  void step(double dt) {
    final w = _wave;
    if (w == null) return;
    final next = w + dt / (still ? 1.2 : 3.2);
    if (w < .5 && next >= .5) {
      _lines.clear();
      _open.clear();
      _drawn = 0;
    }
    _wave = next >= 1 ? null : next;
  }

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Draw or write in the sand'),
    action: TextAction(tr('Let a wave take it'), onTap: _send),
    child: _Surface(
      label: tr('Wet sand'),
      hint: tr('Double tap to let a wave come'),
      onTap: _send,
      onDown: (e, _) {
        final p = e.localPosition;
        final path = Path()
          ..moveTo(p.dx, p.dy)
          ..lineTo(p.dx + .1, p.dy);
        _lines.add(path);
        _open[e.pointer] = (path, p);
        Feel.tap();
      },
      onMove: (e, _) {
        final now = _open[e.pointer];
        if (now == null) return;
        final (path, last) = now;
        final p = e.localPosition;
        if ((p - last).distance < 3) return;
        final mid = (p + last) / 2;
        path.quadraticBezierTo(last.dx, last.dy, mid.dx, mid.dy);
        _open[e.pointer] = (path, p);
        final before = _drawn ~/ 46;
        _drawn += (p - last).distance;
        // The grain under the finger.
        if (_drawn ~/ 46 != before) Feel.tap();
      },
      onUp: (e, _) => _open.remove(e.pointer),
      painter: _SandPainter(this, context.c.dark),
    ),
  );
}

class _SandPainter extends CustomPainter {
  _SandPainter(this.s, this.dark) : super(repaint: s.tick);
  final _SandToolState s;
  final bool dark;

  @override
  void paint(Canvas c, Size size) {
    final sand = dark ? const Color(0xFFB99B72) : const Color(0xFFE6CDA2);
    final deep = mix(sand, const Color(0xFF6A4A2C), .42);
    c.drawRect(Offset.zero & size, fillOf(sand));
    for (var i = 0; i < 90; i++) {
      c.drawCircle(
        Offset(noise(i, 1) * size.width, noise(i, 2) * size.height),
        .6 + noise(i, 3),
        fillOf(deep.withValues(alpha: .28)),
      );
    }
    final w = s._wave;
    // Without the wave the lines just fade.
    final fade = s.still && w != null;
    if (fade) {
      c.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, (1 - w * 2).clamp(0.0, 1.0)),
      );
    }
    for (final p in s._lines) {
      // A raised edge, then the groove.
      c
        ..drawPath(
          p.shift(const Offset(0, 2)),
          lineOf(mix(sand, const Color(0xFFFFFFFF), .5), 17),
        )
        ..drawPath(p, lineOf(deep, 13))
        ..drawPath(
          p.shift(const Offset(0, 2)),
          lineOf(mix(sand, deep, .55), 9),
        );
    }
    if (fade) c.restore();
    if (w == null || fade) return;
    final reach = math.sin(w * math.pi) * 1.25;
    final top = size.height * (1 - reach);
    final edge = Path()..moveTo(0, size.height + 2);
    for (var x = 0.0; x <= size.width + 8; x += 8) {
      edge.lineTo(
        x,
        top + 9 * math.sin(x / 38 + s.time * 2) + 5 * math.sin(x / 17),
      );
    }
    edge
      ..lineTo(size.width, size.height + 2)
      ..close();
    c
      ..drawPath(
        edge.shift(const Offset(0, -10)),
        fillOf(const Color(0x99FFFFFF)),
      )
      ..drawPath(edge, fillOf(const Color(0xFF3D8DA0)))
      ..drawPath(
        edge.shift(const Offset(0, 26)),
        fillOf(const Color(0xFF2F7488)),
      );
  }

  @override
  bool shouldRepaint(_SandPainter old) => old.s != s || old.dark != dark;
}

// -------------------------------------------------------------------- glass

/// Rub a misted window clear and see who is out there.
class GlassTool extends StatefulWidget {
  const GlassTool({super.key});
  @override
  State<GlassTool> createState() => _GlassToolState();
}

class _GlassToolState extends State<GlassTool>
    with SingleTickerProviderStateMixin, _Live {
  static const _visitors = [
    Returned.seal,
    Returned.heron,
    Returned.dinghy,
    Returned.crab,
    Returned.turtle,
    Returned.sailboat,
    Returned.starfish,
  ];
  static const _w = 12, _h = 7;
  int _who = math.Random().nextInt(_visitors.length);
  final _strokes = <Path>[];
  final _open = <int, Path>{};
  final _clean = <int>{};

  /// 1 misted, 0 clear. Falls when enough is wiped, comes back with the next.
  double _mist = 1;
  bool _clear = false;

  Returned get _visitor => _visitors[_who];

  void _finish() {
    if (_clear) return;
    setState(() => _clear = true);
    Feel.settle();
    Feel.play(Sfx.soft);
    Timer(const Duration(milliseconds: 3400), () {
      if (!mounted) return;
      setState(() {
        _clear = false;
        _strokes.clear();
        _open.clear();
        _clean.clear();
      });
    });
  }

  @override
  void step(double dt) {
    final before = _mist;
    _mist = (_mist + (_clear ? -dt / .7 : dt / 1.1)).clamp(0, 1);
    // The next one arrives unseen, behind the first breath of mist.
    if (!_clear && before == 0 && _mist > 0) {
      _who = (_who + 1) % _visitors.length;
    }
  }

  void _mark(Offset p, Size s) {
    final cw = s.width / _w, ch = s.height / _h;
    for (var i = 0; i < _w * _h; i++) {
      final m = Offset((i % _w + .5) * cw, (i ~/ _w + .5) * ch);
      if ((m - p).distance < 30 && _clean.add(i) && _clean.length % 7 == 0) {
        Feel.tap();
      }
    }
    if (_clean.length > _w * _h * .72) _finish();
  }

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Wipe the window'),
    note: _clear ? _visitor.label : tr('Someone is out there.'),
    child: _Surface(
      label: tr('A misted window'),
      hint: tr('Double tap to wipe it clear'),
      onTap: _finish,
      onDown: (e, s) {
        final p = e.localPosition;
        final path = Path()
          ..moveTo(p.dx, p.dy)
          ..lineTo(p.dx + .1, p.dy);
        _strokes.add(path);
        _open[e.pointer] = path;
        _mark(p, s);
      },
      onMove: (e, s) {
        final p = e.localPosition;
        _open[e.pointer]?.lineTo(p.dx, p.dy);
        final n = (e.localDelta.distance / 18).ceil();
        for (var i = 0; i < n; i++) {
          _mark(p - e.localDelta * (i / n), s);
        }
      },
      onUp: (e, _) => _open.remove(e.pointer),
      painter: _GlassPainter(this),
    ),
  );
}

class _GlassPainter extends CustomPainter {
  _GlassPainter(this.s) : super(repaint: s.tick);
  final _GlassToolState s;

  @override
  void paint(Canvas c, Size size) {
    final sea = size.height * .6;
    c
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, sea), const [
            Color(0xFF2B4468),
            Color(0xFFF0A878),
          ]),
      )
      ..drawCircle(
        Offset(size.width * .2, sea - 26),
        19,
        fillOf(const Color(0xFFFFE9BD)),
      )
      ..drawRect(
        Rect.fromLTRB(0, sea, size.width, size.height),
        fillOf(const Color(0xFF386C86)),
      );
    for (var i = 0; i < 9; i++) {
      final x = noise(i, 5) * size.width + 6 * math.sin(s.drift * .8 + i);
      final y = sea + 8 + (size.height - sea - 12) * noise(i, 6);
      c.drawLine(
        Offset(x, y),
        Offset(x + 22, y),
        lineOf(const Color(0x66FFE3C4), 2),
      );
    }
    final onLand = !(returnedPlaces[s._visitor]?.sea ?? false);
    if (onLand) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * .56, size.height * 1.02),
          width: size.width * .8,
          height: size.height * .42,
        ),
        fillOf(const Color(0xFF2F5A50)),
      );
    }
    c
      ..save()
      ..translate(size.width * .56, size.height * .86)
      ..scale(size.height / 190);
    drawReturned(c, s._visitor, s.drift, ReturnedInk.page);
    c.restore();

    if (s._mist > 0) {
      final all = Offset.zero & size;
      c
        ..saveLayer(all, Paint()..color = Color.fromRGBO(0, 0, 0, s._mist))
        ..drawRect(all, fillOf(const Color(0xFFC3D3DA)));
      for (var i = 0; i < 46; i++) {
        c.drawCircle(
          Offset(noise(i, 8) * size.width, noise(i, 9) * size.height),
          1.2 + 2.6 * noise(i, 10),
          fillOf(const Color(0x80EEF6F8)),
        );
      }
      final rub = lineOf(const Color(0xFF000000), 52)
        ..blendMode = BlendMode.dstOut;
      for (final p in s._strokes) {
        c.drawPath(p, rub);
      }
      c.restore();
    }
    // The cross of the window frame.
    final bar = lineOf(const Color(0xFFF3ECDD), 5);
    c
      ..drawLine(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height),
        bar,
      )
      ..drawLine(
        Offset(0, size.height * .34),
        Offset(size.width, size.height * .34),
        bar,
      );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.s != s;
}

// -------------------------------------------------------------------- stars

/// Draw from star to star until a picture stands in the sky.
class StarsTool extends StatefulWidget {
  const StarsTool({super.key});
  @override
  State<StarsTool> createState() => _StarsToolState();
}

class _StarsToolState extends State<StarsTool>
    with SingleTickerProviderStateMixin, _Live {
  int _figure = math.Random().nextInt(constellations.length);
  int _at = 0; // how many lines are drawn
  Offset? _finger;
  double _glow = 0;
  bool _done = false;

  Constellation get _now => constellations[_figure];
  String get _name => switch (_now.name) {
    'boat' => tr('A sailing boat'),
    'gull' => tr('A gull'),
    'fish' => tr('A fish'),
    'house' => tr('A house by the sea'),
    'whale' => tr('A whale'),
    _ => tr('An anchor'),
  };

  static Offset place((double, double) p, Size s) {
    final k = math.min(s.width / 1.5, s.height) * .84;
    return Offset(
      s.width / 2 + (p.$1 - .5) * k * 1.3,
      s.height / 2 + (p.$2 - .5) * k,
    );
  }

  void _join() {
    if (_done) return;
    setState(() => _at++);
    Feel.light();
    Feel.play(Sfx.soft, volume: .5);
    if (_at < _now.stars.length - 1) return;
    _finger = null;
    setState(() => _done = true);
    Feel.settle();
    Feel.play(Sfx.lantern, volume: .7);
    Timer(const Duration(milliseconds: 2800), () {
      if (!mounted) return;
      setState(() {
        _figure = (_figure + 1) % constellations.length;
        _at = 0;
        _done = false;
      });
    });
  }

  void _reach(Offset p, Size s) {
    if (_done) return;
    _finger = p;
    if ((place(_now.stars[_at + 1], s) - p).distance < 27) _join();
  }

  @override
  void step(double dt) =>
      _glow = (_glow + (_done ? dt / .8 : -dt / .5)).clamp(0, 1);

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Join the stars'),
    note: _done
        ? _name
        : _at == 0
        ? tr('Draw to the star that pulses.')
        : tr('What will it be?'),
    child: _Surface(
      label: tr('Stars'),
      hint: tr('Double tap to draw the next line'),
      onTap: _join,
      onDown: (e, s) => _reach(e.localPosition, s),
      onMove: (e, s) => _reach(e.localPosition, s),
      onUp: (_, _) => _finger = null,
      painter: _StarsPainter(this),
    ),
  );
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.s) : super(repaint: s.tick);
  final _StarsToolState s;

  @override
  void paint(Canvas c, Size size) {
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          const [Color(0xFF0C1A30), Color(0xFF223F5E)],
        ),
    );
    for (var i = 0; i < 50; i++) {
      c.drawCircle(
        Offset(noise(i, 21) * size.width, noise(i, 22) * size.height),
        .5 + .7 * noise(i, 23),
        fillOf(
          Colors.white.withValues(
            alpha: .25 + .15 * math.sin(s.drift * 1.5 + i),
          ),
        ),
      );
    }
    final pts = [for (final p in s._now.stars) _StarsToolState.place(p, size)];
    final line = lineOf(
      mix(const Color(0xFFBFD8EE), const Color(0xFFFFD58A), s._glow),
      2.4 + 1.2 * s._glow,
    );
    for (var i = 0; i < s._at; i++) {
      c.drawLine(pts[i], pts[i + 1], line);
    }
    final finger = s._finger;
    if (finger != null && !s._done) {
      c.drawLine(pts[s._at], finger, lineOf(const Color(0x99BFD8EE), 2));
    }
    final g = Glows();
    final beat = .5 + .5 * math.sin(s.drift * 4);
    for (final (i, p) in pts.indexed) {
      final lit = i <= s._at, next = i == s._at + 1;
      g.add(
        p,
        (lit ? 15 : 9) + (next ? 9 + 7 * beat : 0) + 9 * s._glow,
        (lit || next ? const Color(0xFFFFCB6B) : const Color(0xFFDCEBFA))
            .withValues(alpha: lit || next ? .85 : .5),
      );
    }
    g.paint(c);
    for (final p in pts) {
      c.drawCircle(p, 3, fillOf(Colors.white));
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.s != s;
}

// ------------------------------------------------------------------- stones

/// Flick a flat stone over still water.
class StonesTool extends StatefulWidget {
  const StonesTool({super.key});
  @override
  State<StonesTool> createState() => _StonesToolState();
}

class _StonesToolState extends State<StonesTool>
    with SingleTickerProviderStateMixin, _Live {
  VelocityTracker? _track;
  Offset? _hand; // how far the stone is pulled while held
  Offset _from = Offset.zero;

  /// The stone in the air: hops in all, its side drift, and the time so far.
  int _hops = 0;
  double _side = 0, _air = 0;
  int _hop = 0;
  bool _flying = false;
  final _rings = <(Offset, double, double)>[]; // place, size, born
  int? _result;
  int _best = 0;
  bool _weak = false;

  static const home = Offset(.5, .84);

  /// Where hop [k] touches the water, in parts of the surface.
  Offset _touch(int k) {
    final u = 1 - math.pow(.74, k).toDouble();
    return Offset(home.dx + _side * u * .5, lerp(home.dy, .25, u));
  }

  void _throw(double speed, double side) {
    if (_flying) return;
    _hops = skips(speed);
    _side = side.clamp(-.9, .9);
    _hop = 0;
    _air = 0;
    _flying = true;
    _hand = null;
    Feel.medium();
    setState(() => _weak = false);
  }

  static double _time(int hop) => math.max(.13, .42 * math.pow(.9, hop));

  /// Where the stone is now, and how high above the water.
  (Offset, double) get stone {
    if (!_flying) return (home, 0);
    final u = (_air / _time(_hop)).clamp(0.0, 1.0);
    return (
      Offset.lerp(_touch(_hop), _touch(_hop + 1), u)!,
      math.sin(u * math.pi) * .17 * math.pow(.8, _hop),
    );
  }

  @override
  void step(double dt) {
    _rings.removeWhere((r) => time - r.$3 > 1.8);
    if (!_flying) return;
    _air += dt;
    if (_air < _time(_hop)) return;
    _air = 0;
    _hop++;
    final far = 1 - (home.dy - _touch(_hop).dy);
    _rings.add((_touch(_hop), math.max(.3, far), time));
    _hop < _hops ? Feel.light() : Feel.tap();
    Feel.play(Sfx.tap, volume: .5);
    if (_hop < _hops) return;
    _flying = false;
    setState(() {
      _result = _hops;
      _best = math.max(_best, _hops);
    });
  }

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Skip a stone'),
    note: _weak
        ? tr('Flick it up, over the water.')
        : _result == null
        ? tr('Flick up. Faster goes further.')
        : _best > _result!
        ? '${trn(_result!, '{n} skip', '{n} skips')} · ${tr('furthest {n}', {'n': _best})}'
        : trn(_result!, '{n} skip', '{n} skips'),
    child: _Surface(
      label: tr('A stone by still water'),
      hint: tr('Double tap to throw it'),
      onTap: () {
        final r = math.Random();
        _throw(700 + r.nextDouble() * 2200, r.nextDouble() * 1.2 - .6);
      },
      onDown: (e, _) {
        if (_flying) return;
        _track = VelocityTracker.withKind(e.kind)
          ..addPosition(e.timeStamp, e.localPosition);
        _from = e.localPosition;
        _hand = Offset.zero;
        Feel.tap();
      },
      onMove: (e, _) {
        _track?.addPosition(e.timeStamp, e.localPosition);
        if (_hand != null) _hand = e.localPosition - _from;
      },
      onUp: (e, _) {
        final v = _track?.getVelocity().pixelsPerSecond;
        _track = null;
        _hand = null;
        if (v == null || _flying) return;
        v.dy > -160
            ? setState(() => _weak = true)
            : _throw(v.distance, v.dx / v.dy.abs());
      },
      painter: _StonesPainter(this),
    ),
  );
}

class _StonesPainter extends CustomPainter {
  _StonesPainter(this.s) : super(repaint: s.tick);
  final _StonesToolState s;

  @override
  void paint(Canvas c, Size size) {
    Offset at(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    final line = size.height * .2;
    c
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, size.height),
            const [
              Color(0xFFF2B98C),
              Color(0xFFF7D9AE),
              Color(0xFF6FA6B4),
              Color(0xFF235A74),
            ],
            const [0, .195, .205, 1],
          ),
      )
      ..drawPath(
        smooth([
          0, line, 0, line - 12, size.width * .2, line - 20, //
          size.width * .42, line - 5, size.width * .5, line,
        ], close: true),
        fillOf(const Color(0xFF55708A)),
      );
    for (var i = 0; i < 12; i++) {
      final f = noise(i, 31);
      final y = line + 8 + (size.height - line - 14) * f;
      final x = noise(i, 32) * size.width + 5 * math.sin(s.drift * .7 + i);
      c.drawLine(
        Offset(x, y),
        Offset(x + 10 + 26 * f, y),
        lineOf(const Color(0x40FFFFFF), 1 + f),
      );
    }
    for (final (p, big, born) in s._rings) {
      final age = (s.time - born) / 1.8;
      for (final late in const [0.0, .22]) {
        final a = (age - late).clamp(0.0, 1.0);
        if (a <= 0) continue;
        c.drawOval(
          Rect.fromCenter(
            center: at(p),
            width: 92 * big * a,
            height: 26 * big * a,
          ),
          lineOf(Color.fromRGBO(255, 255, 255, .75 * (1 - a)), 2),
        );
      }
    }
    final (p, high) = s.stone;
    final k = lerp(.28, 1, ((p.dy - .2) / .64).clamp(0, 1));
    final foot = at(p);
    final pull = s._hand == null
        ? Offset.zero
        : Offset(
            s._hand!.dx.clamp(-40.0, 40.0),
            s._hand!.dy.clamp(-26.0, 22.0),
          );
    final body = foot + pull - Offset(0, high * size.height);
    c
      ..drawOval(
        Rect.fromCenter(center: foot + pull, width: 42 * k, height: 11 * k),
        fillOf(const Color(0x33000000)),
      )
      ..drawOval(
        Rect.fromCenter(
          center: body - Offset(0, 5 * k),
          width: 46 * k,
          height: 20 * k,
        ),
        fillOf(const Color(0xFF3A444E)),
      )
      ..drawOval(
        Rect.fromCenter(
          center: body - Offset(5 * k, 8 * k),
          width: 24 * k,
          height: 7 * k,
        ),
        fillOf(const Color(0xFF76838F)),
      );
  }

  @override
  bool shouldRepaint(_StonesPainter old) => old.s != s;
}

// --------------------------------------------------------------------- turn

/// Turn the great lens by hand. The lighthouse above turns with it.
class TurnTool extends StatefulWidget {
  const TurnTool({super.key, required this.onTurn});

  /// The angle in radians since the start.
  final ValueChanged<double> onTurn;
  @override
  State<TurnTool> createState() => _TurnToolState();
}

class _TurnToolState extends State<TurnTool>
    with SingleTickerProviderStateMixin, _Live {
  static const _click = math.pi / 10;
  double _angle = 0, _speed = 0;
  double? _held; // the direction of the finger
  double _moved = 0;
  int _turns = 0;

  void _by(double d) {
    final before = (_angle / _click).floor();
    _angle += d;
    if ((_angle / _click).floor() != before) Feel.tap();
    widget.onTurn(_angle);
    final turns = (_angle.abs() / (2 * math.pi)).floor();
    if (turns > _turns) {
      Feel.medium();
      setState(() => _turns = turns);
    }
  }

  @override
  void step(double dt) {
    if (_held != null) {
      if (dt > 0) _speed = lerp(_speed, _moved / dt, .3);
      _moved = 0;
      return;
    }
    if (_speed.abs() < .05) return;
    // It runs on by itself, and comes to rest.
    _by(_speed * dt);
    _speed *= math.exp(-.7 * dt);
  }

  static double _dir(Offset p, Size s) => (p - s.center(Offset.zero)).direction;

  @override
  Widget build(BuildContext context) => _Play(
    title: tr('Turn the lamp'),
    note: _turns == 0
        ? tr('Round and round. Look up: it moves with you.')
        : trn(_turns, '{n} turn', '{n} turns'),
    child: _Surface(
      label: tr('The lens of the lighthouse'),
      hint: tr('Double tap to give it a push'),
      onTap: () => still ? _by(math.pi / 4) : _speed += 3,
      onDown: (e, s) {
        _held = _dir(e.localPosition, s);
        _speed = 0;
        _moved = 0;
        Feel.light();
      },
      onMove: (e, s) {
        if (_held == null) return;
        final now = _dir(e.localPosition, s);
        var d = now - _held!;
        if (d > math.pi) d -= 2 * math.pi;
        if (d < -math.pi) d += 2 * math.pi;
        _held = now;
        _moved += d;
        _by(d);
      },
      onUp: (_, _) {
        _held = null;
        _speed = still ? 0 : _speed.clamp(-14, 14);
      },
      painter: _TurnPainter(this, context.c),
    ),
  );
}

class _TurnPainter extends CustomPainter {
  _TurnPainter(this.s, this.c) : super(repaint: s.tick);
  final _TurnToolState s;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.center(Offset.zero), r = size.height * .44;
    const glass = Color(0xFFFFE2A6), brass = Color(0xFFB98A45);
    canvas.drawRect(Offset.zero & size, fillOf(c.raised));
    Glows()
      ..add(m, r * 1.9, c.light.withValues(alpha: .35))
      ..paint(canvas);
    canvas
      ..save()
      ..translate(m.dx, m.dy)
      ..rotate(s._angle)
      ..drawCircle(Offset.zero, r, fillOf(brass))
      ..drawCircle(Offset.zero, r - 9, fillOf(const Color(0xFF274253)));
    for (var i = 0; i < 20; i++) {
      final d = Offset.fromDirection(i * math.pi / 10);
      canvas.drawLine(
        d * (r - 7),
        d * (r - 2),
        lineOf(const Color(0xFF6E4E20), 2),
      );
    }
    for (var i = 0; i < 8; i++) {
      canvas
        ..save()
        ..rotate(i * math.pi / 4);
      final pane = Path()
        ..moveTo(r * .34, -r * .09)
        ..lineTo(r * .8, -r * .25)
        ..quadraticBezierTo(r * .92, 0, r * .8, r * .25)
        ..lineTo(r * .34, r * .09)
        ..close();
      // Two panes shine: those are the two beams.
      final beam = i % 4 == 0;
      canvas
        ..drawPath(pane, fillOf(beam ? glass : const Color(0xFF6C93A6)))
        ..drawPath(pane, lineOf(brass, 2))
        ..restore();
    }
    canvas
      ..drawCircle(Offset.zero, r * .25, fillOf(const Color(0xFFFFF4D6)))
      ..drawCircle(Offset.zero, r * .25, lineOf(brass, 3))
      // The knob to hold.
      ..drawCircle(Offset(0, -r + 5), 13, fillOf(c.text))
      ..drawCircle(Offset(0, -r + 5), 5, fillOf(c.raised))
      ..restore();
  }

  @override
  bool shouldRepaint(_TurnPainter old) => old.s != s || old.c != c;
}

// -------------------------------------------------------------------- pairs

/// Twelve shells, six pairs from the coast.
class PairsTool extends StatefulWidget {
  const PairsTool({super.key});
  @override
  State<PairsTool> createState() => _PairsToolState();
}

class _PairsToolState extends State<PairsTool> {
  static const _faces = [
    Returned.crab,
    Returned.starfish,
    Returned.turtle,
    Returned.heron,
    Returned.sailboat,
    Returned.seal,
  ];
  var _game = PairsGame();
  bool _busy = false;

  Future<void> _open(int i) async {
    if (_busy) return;
    final r = _game.open(i);
    if (r == null) return;
    setState(() {});
    switch (r) {
      case PairStep.first:
        Feel.light();
      case PairStep.pair:
        Feel.settle();
        Feel.play(Sfx.soft);
        if (!_game.done) return;
        Feel.play(Sfx.coin, volume: .6);
        await Future<void>.delayed(const Duration(milliseconds: 1800));
        if (mounted) setState(() => _game = PairsGame());
      case PairStep.apart:
        Feel.tap();
        _busy = true;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        _busy = false;
        if (mounted) setState(_game.close);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final height = (MediaQuery.sizeOf(context).height * .28).clamp(
      150.0,
      244.0,
    );
    return _Play(
      title: tr('Find the pairs'),
      note: _game.done
          ? tr('Everyone found each other.')
          : tr('{n} of {of} pairs', {'n': _game.found.length ~/ 2, 'of': 6}),
      child: SizedBox(
        height: height,
        child: Column(
          spacing: 8,
          children: [
            for (var row = 0; row < 3; row++)
              Expanded(
                child: Row(
                  spacing: 8,
                  children: [
                    for (var i = row * 4; i < row * 4 + 4; i++)
                      Expanded(child: _card(c, i)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(Palette c, int i) {
    final up = _game.isOpen(i), found = _game.found.contains(i);
    final face = _faces[_game.cards[i]];
    return Press(
      haptic: false,
      label: up ? face.label : tr('Card {n}', {'n': i + 1}),
      onTap: up ? null : () => unawaited(_open(i)),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          color: found
              ? c.light.withValues(alpha: .28)
              : up
              ? const Color(0xFFBFE0E6)
              : const Color(0xFF2F7488),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Swap(
          resize: false,
          alignment: Alignment.center,
          child: SizedBox.expand(
            key: ValueKey(up),
            child: CustomPaint(painter: _CardPainter(up ? face : null)),
          ),
        ),
      ),
    );
  }
}

class _CardPainter extends CustomPainter {
  const _CardPainter(this.face);
  final Returned? face;

  @override
  void paint(Canvas c, Size s) {
    final f = face;
    if (f != null) {
      final k = math.min(s.width / 112, s.height / 96);
      final tall = f == Returned.heron || f == Returned.sailboat;
      c
        ..translate(s.width / 2, s.height * (tall ? .9 : .76))
        ..scale(tall ? k * .78 : k);
      drawReturned(c, f, 3, ReturnedInk.page);
      return;
    }
    // A scallop shell.
    final r = s.height * .3, m = Offset(s.width / 2, s.height * .72);
    for (var i = -3; i <= 3; i++) {
      c.drawLine(
        m,
        m + Offset.fromDirection(-math.pi / 2 + i * .32) * r * 1.45,
        lineOf(const Color(0x8CE9F6F8), 3),
      );
    }
    c.drawCircle(m, 4, fillOf(const Color(0xCCE9F6F8)));
  }

  @override
  bool shouldRepaint(_CardPainter old) => old.face != face;
}
