import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../domain/milestones.dart';
import '../../store/app_store.dart';
import '../companion/gale.dart';
import 'places.dart';

/// Twelve places along the shore path. The light reaches as far as you came.
class JourneyPage extends StatefulWidget {
  const JourneyPage({super.key});
  @override
  State<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends State<JourneyPage> {
  final _scroll = ScrollController();
  bool _placed = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.c;
    final earned = store.milestones;
    final next = store.next;
    final goal = store.goal;
    final saved = store.standing.moneySaved;
    // On a longer journey, opens near where the user stands.
    if (!_placed && earned.length > 2) {
      _placed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients || !mounted) return;
        final y = 330.0 + (earned.length - 1) * ShorePath.step - 260;
        _scroll.jumpTo(y.clamp(0, _scroll.position.maxScrollExtent));
      });
    }
    return SafeArea(
      bottom: false,
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Text(tr('Journey'), style: Type.title),
                ),
                const SizedBox(height: 16),
                if (next != null && store.standing.started) ...[
                  Text(
                    tr('Next: {place}', {
                      'place': Content.milestones[next.milestone]!.place,
                    }),
                    style: Type.strong,
                  ),
                  const SizedBox(height: 8),
                  Meter(value: next.fraction),
                  const SizedBox(height: 6),
                  Text(
                    tr('{time} to go', {'time': spanText(next.remainingMs)}),
                    style: Type.small.copyWith(color: c.muted),
                  ),
                ] else if (next != null)
                  Text(
                    tr('The path starts on {date}.', {
                      'date': longDate(store.standing.quitAt),
                    }),
                    style: Type.body.copyWith(color: c.muted),
                  ),
                const SizedBox(height: 18),
                Rows([
                  if (store.standing.started)
                    NavRow(
                      icon: Ic.play,
                      title: tr('Your coast over time'),
                      sub: tr('Watch it change from the first day'),
                      onTap: () => unawaited(context.push('/coast')),
                    ),
                  NavRow(
                    icon: Ic.goal,
                    title: goal?.title ?? tr('Save for something'),
                    sub: goal == null
                        ? tr('Give your savings a name')
                        : tr('{saved} of {price}, estimate', {
                            'saved': money(
                              math.min(saved, goal.price),
                              store.settings.currency,
                            ),
                            'price': money(goal.price, store.settings.currency),
                          }),
                    onTap: () => unawaited(context.push('/money')),
                  ),
                  if (store.selfies.length > 1)
                    NavRow(
                      icon: Ic.image,
                      title: tr('Your photos'),
                      sub: tr('Look at two side by side'),
                      onTap: () => unawaited(context.push('/compare')),
                    ),
                ]),
                const SizedBox(height: 8),
              ],
            ),
          ),
          ShorePath(earned: earned, outfit: store.equipped(ShopSlot.outfit)),
        ],
      ),
    );
  }
}

/// The path itself: sea on one side, land on the other, a light at each place.
class ShorePath extends StatefulWidget {
  const ShorePath({super.key, required this.earned, required this.outfit});
  final Set<Milestone> earned;
  final ShopItem outfit;
  static const step = 196.0;

  /// Where the place [i] stands, for a width of [w].
  static Offset at(int i, double w) =>
      Offset(w * (i.isEven ? .33 : .67), 150 + i * step);

  @override
  State<ShorePath> createState() => _ShorePathState();
}

class _ShorePathState extends State<ShorePath>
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, c = context.c;
      final reached = widget.earned.length;
      final far = Milestone.values.length;
      final here = ShorePath.at(math.max(0, reached - 1), w);
      return SizedBox(
        height: 150 + (far - 1) * ShorePath.step + 130,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _ShorePainter(_clock, reached, c)),
              ),
            ),
            for (final (i, m) in Milestone.values.indexed)
              _place(context, i, m, w),
            if (reached > 0)
              Positioned(
                // On the outer side, so the name stays free.
                left: here.dx < w / 2
                    ? math.max(6, here.dx - 108)
                    : math.min(w - 60, here.dx + 54),
                top: here.dy - 66,
                child: Gale(size: 54, outfit: widget.outfit),
              ),
          ],
        ),
      );
    },
  );

  Widget _place(BuildContext context, int i, Milestone m, double w) {
    final p = ShorePath.at(i, w), c = context.c;
    final text = Content.milestones[m]!;
    final on = widget.earned.contains(m);
    final left = p.dx < w / 2;
    final label = Column(
      crossAxisAlignment: left
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          text.when,
          style: Type.label.copyWith(color: on ? c.lightText : c.muted),
        ),
        Text(
          text.title,
          textAlign: left ? TextAlign.start : TextAlign.end,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Type.strong.copyWith(color: on ? c.text : c.muted),
        ),
      ],
    );
    const art = 132.0;
    return Positioned(
      left: 0,
      right: 0,
      top: p.dy - art * .86 + 16,
      child: Press(
        scale: .97,
        label:
            '${text.when}. ${text.title}. ${on ? tr('Reached') : tr('Still ahead')}',
        onTap: () => unawaited(context.push('/milestone/${m.name}')),
        child: Row(
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (left)
              SizedBox(width: p.dx - art / 2)
            else
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: 24, right: 12, bottom: 12),
                  child: label,
                ),
              ),
            Hero(
              tag: 'place-${m.name}',
              child: Glide(
                value: on ? 1 : 0,
                duration: Motion.scene,
                builder: (_, v, _) => PlaceArt(m, size: art, lit: v),
              ),
            ),
            if (left)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: 12, right: 24, bottom: 12),
                  child: label,
                ),
              )
            else
              SizedBox(width: w - p.dx - art / 2),
          ],
        ),
      ),
    );
  }
}

class _ShorePainter extends CustomPainter {
  _ShorePainter(this.clock, this.reached, this.c) : super(repaint: clock);
  final SceneClock clock;
  final int reached;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, t = clock.time;
    final sea = c.dark ? const Color(0xFF10293A) : const Color(0xFFBFD9DF);
    final land = c.dark ? const Color(0xFF183238) : const Color(0xFFD5E2D3);
    final last = Milestone.values.length - 1;
    canvas.clipRect(Offset.zero & size);
    // Fades in from the page above.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.ground, sea],
          stops: const [0, .035],
        ).createShader(Offset.zero & size),
    );
    for (var i = 0; i < size.height / 46; i++) {
      final y = 70.0 + i * 46;
      final x = w * noise(i, 90) - 30 + 10 * math.sin(t * .35 + i);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(12, -6, 24, 0)
          ..relativeQuadraticBezierTo(12, 6, 24, 0),
        lineOf((c.dark ? const Color(0xFF2B5266) : const Color(0xFF9DC3CC)), 2),
      );
    }

    Path road(int from, int to) {
      final a = ShorePath.at(from, w);
      final p = Path()..moveTo(a.dx, a.dy + 20);
      for (var i = from; i < to; i++) {
        final a = ShorePath.at(i, w), b = ShorePath.at(i + 1, w);
        p.cubicTo(a.dx, a.dy + 110, b.dx, b.dy - 90, b.dx, b.dy + 20);
      }
      return p;
    }

    final whole = road(0, last);
    canvas
      ..drawPath(whole, lineOf(land, 128))
      ..drawPath(
        whole,
        lineOf(
          mix(
            land,
            c.dark ? const Color(0xFFFFFFFF) : const Color(0xFF406050),
            .05,
          ),
          104,
        ),
      );
    // A dotted path: lit as far as the user came.
    final metric = whole.computeMetrics().first;
    final done = reached == 0
        ? 0.0
        : road(
            0,
            math.min(reached - 1, last),
          ).computeMetrics().fold(0.0, (double n, m) => n + m.length);
    final glow = Glows();
    for (var d = 0.0; d < metric.length; d += 17) {
      final p = metric.getTangentForOffset(d)!.position;
      final on = d <= done + 1 && reached > 1;
      canvas.drawCircle(p, 3, fillOf(on ? c.light : c.line));
      if (on && c.dark) glow.add(p, 13, c.light.withValues(alpha: .3));
    }
    glow.paint(canvas);
    // Mist over what is still ahead.
    if (reached <= last) {
      final y = ShorePath.at(reached, w).dy + 60;
      canvas.drawRect(
        Rect.fromLTRB(0, y, w, size.height),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              c.ground.withValues(alpha: 0),
              c.ground.withValues(alpha: .5),
            ],
            stops: const [0, .3],
          ).createShader(Rect.fromLTRB(0, y, w, size.height)),
      );
    }
  }

  @override
  bool shouldRepaint(_ShorePainter old) => old.reached != reached || old.c != c;
}
