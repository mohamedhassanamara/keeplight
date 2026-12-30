import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
import '../../domain/milestones.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';
import '../journey/money_page.dart' show Jar;
import '../journey/photos.dart' show addSelfie;
import '../journey/places.dart';
import '../keeper/badge.dart';

/// For looking at the moments in a debug build.
Moment demoMoment() => switch (Demo.option('moment')) {
  'rank' => const RankMoment(Rank.mate, Rank.keeper),
  'goal' => const GoalMoment(
    WishItem(id: 0, title: 'Train to see my sister', price: 120, createdAt: 0),
  ),
  _ => const MilestoneMoment(Milestone.mo1),
};

/// A place reached, a rank, a goal. Anticipation: it goes dark and the beam
/// searches. Action: the light finds it, with sound and touch. Settling: the
/// words come in and everything rests.
class MomentScreen extends StatefulWidget {
  const MomentScreen({super.key, required this.moment});
  final Moment moment;
  @override
  State<MomentScreen> createState() => _MomentScreenState();
}

/// When the light arrives, as a part of the whole.
const _at = .36;

class _MomentScreenState extends State<MomentScreen>
    with TickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  late final _clock = SceneClock(this);
  late final _shine = CurvedAnimation(
    parent: _play,
    curve: const Interval(_at + .1, _at + .34),
  );
  bool _begun = false, _hit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (Motion.reduced(context)) {
      // No searching beam and no flight: it is there, the words fade in.
      _play.duration = const Duration(milliseconds: 1400);
      _play.value = _at;
    } else {
      _clock.run(true);
      Feel.swell(1500, .05, .5);
    }
    _play.addListener(_beat);
    unawaited(_play.forward());
  }

  void _beat() {
    if (_hit || _play.value < _at) return;
    _hit = true;
    Feel.stopTouch();
    Feel.settle();
    Feel.play(switch (widget.moment) {
      RankMoment() => Sfx.rank,
      GoalMoment() => Sfx.coin,
      _ => Sfx.place,
    });
  }

  @override
  void dispose() {
    _shine.dispose();
    _play.dispose();
    _clock.dispose();
    super.dispose();
  }

  (String, String, String) _words(Moment m) => switch (m) {
    MilestoneMoment(:final milestone) => (
      Content.milestones[milestone]!.when,
      Content.milestones[milestone]!.title,
      Content.milestones[milestone]!.body,
    ),
    RankMoment(:final to) => (tr('Your new rank'), to.label, to.about),
    GoalMoment(:final wish) => (
      tr('Saved'),
      wish.title,
      tr(
        '{price} that stayed with you, as an estimate. It is time to get it.',
        {
          'price': money(
            wish.price,
            context.read<AppStore>().settings.currency,
          ),
        },
      ),
    ),
    _ => ('', '', ''),
  };

  @override
  Widget build(BuildContext context) => Theme(
    data: buildTheme(Palette.night),
    child: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final m = widget.moment, c = context.c;
    final (small, title, body) = _words(m);
    return Scaffold(
      backgroundColor: const Color(0xFF07111A),
      body: DefaultTextStyle(
        style: Type.body.copyWith(color: c.text, fontFamily: Type.family),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _LightPainter(_play, _clock)),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Gap.edge),
                child: Column(
                  children: [
                    Expanded(
                      flex: 6,
                      child: Align(
                        alignment: const Alignment(0, .35),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AnimatedBuilder(
                            animation: _play,
                            builder: (_, _) => _art(m),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _In(
                              _play,
                              .5,
                              Text(
                                small,
                                style: Type.label.copyWith(
                                  color: c.light,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _In(
                              _play,
                              .55,
                              Semantics(
                                container: true,
                                header: true,
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: Type.title.copyWith(fontSize: 34),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _In(
                              _play,
                              .64,
                              Text(
                                body,
                                textAlign: TextAlign.center,
                                style: Type.body.copyWith(color: c.muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _In(
                      _play,
                      .78,
                      Column(
                        spacing: 4,
                        children: [
                          LampButton(
                            tr('Onwards'),
                            onTap: () => leave(context),
                          ),
                          if (m is MilestoneMoment)
                            TextAction(
                              tr('Add a photo of today'),
                              color: c.text,
                              onTap: () async {
                                await addSelfie(context, m.milestone);
                                if (context.mounted) leave(context);
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconTap(
                    Ic.close,
                    label: tr('Close'),
                    onTap: () => leave(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _art(Moment m) {
    final v = _play.value;
    final still = Motion.reduced(context);
    // Draws in a little, then springs out as the light lands.
    final lit = still ? 1.0 : ramp(v, _at, _at + .14);
    final scale = still
        ? 1.0
        : v < _at
        ? .86 - .06 * ramp(v, .12, _at)
        : lerp(.8, 1, Motion.lively.transform(ramp(v, _at, .74)));
    return Opacity(
      opacity: still ? 1 : ramp(v, 0, .1),
      child: Transform.scale(
        scale: scale,
        child: switch (m) {
          MilestoneMoment(:final milestone) => PlaceArt(
            milestone,
            size: 300,
            lit: lit,
          ),
          RankMoment(:final from, :final to) => RankBadge(
            v < _at + .03 && !still ? from : to,
            size: 250,
            frame: context.read<AppStore>().equipped(ShopSlot.frame),
            shine: still ? null : _shine,
          ),
          GoalMoment() => Jar(fill: lit > 0 ? 1 : .82, size: 250),
          _ => const SizedBox(),
        },
      ),
    );
  }
}

/// Fades and rises in from [at] on.
class _In extends StatelessWidget {
  const _In(this.play, this.at, this.child);
  final Animation<double> play;
  final double at;
  final Widget child;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: play,
    child: child,
    builder: (_, child) {
      final v = Curves.easeOutCubic.transform(ramp(play.value, at, at + .2));
      return Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, Motion.reduced(context) ? 0 : 18 * (1 - v)),
          child: child,
        ),
      );
    },
  );
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.play, this.clock)
    : super(repaint: Listenable.merge([play, clock]));
  final Animation<double> play;
  final SceneClock clock;

  static const _warm = Color(0xFFFFE2A0);

  @override
  void paint(Canvas c, Size s) {
    final v = play.value, t = clock.time;
    final m = Offset(s.width / 2, s.height * .36);
    for (var i = 0; i < 60; i++) {
      c.drawCircle(
        Offset(s.width * noise(i, 61), s.height * .8 * noise(i, 62)),
        .7 + noise(i, 63),
        fillOf(
          const Color(0xFFEAF2F5)
              .withValues(alpha: .15 + .25 * (.5 + .5 * math.sin(t + i))),
        ),
      );
    }
    // The beam, from the corner, swinging until it finds the spot.
    final from = Offset(s.width * 1.02, s.height * .92);
    final search = Curves.easeInOutCubic.transform(ramp(v, .02, _at));
    final angle =
        (m - from).direction +
        lerp(-.75, 0, search) +
        .08 * math.sin(search * math.pi * 2);
    final width = lerp(.05, .15, ramp(v, _at - .04, _at + .1));
    final len = s.height * 1.3;
    final strength = ramp(v, 0, .08) * lerp(.4, .22, ramp(v, .5, 1));
    Offset ray(double a) => from + Offset(math.cos(a), math.sin(a)) * len;
    final a = ray(angle - width), b = ray(angle + width);
    c.drawPath(
      poly([from.dx, from.dy, a.dx, a.dy, b.dx, b.dy]),
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            from.dx / s.width * 2 - 1,
            from.dy / s.height * 2 - 1,
          ),
          radius: 1.9,
          colors: [
            _warm.withValues(alpha: strength),
            _warm.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & s),
    );
    final hit = ramp(v, _at, _at + .1);
    if (hit == 0) return;
    final flash = 1 - ramp(v, _at + .02, _at + .3);
    (Glows()..add(
          m,
          190 + 90 * flash,
          const Color(0xFFFFC55C).withValues(alpha: .34 * hit + .3 * flash),
        ))
        .paint(c);
    final ring = Curves.easeOutCubic.transform(ramp(v, _at, _at + .3));
    if (ring < 1) {
      c.drawCircle(
        m,
        80 + 220 * ring,
        lineOf(_warm.withValues(alpha: .6 * (1 - ring)), 3 * (1 - ring) + .5),
      );
    }
    // Sparks fly, slow down and float.
    final fly = Curves.easeOutQuart.transform(ramp(v, _at, _at + .42));
    final fade = 1 - ramp(v, .72, 1) * .75;
    for (var i = 0; i < 54; i++) {
      final a = noise(i, 71) * math.pi * 2;
      final r = 70 + (70 + 150 * noise(i, 72)) * fly;
      c.drawCircle(
        m +
            Offset(
              math.cos(a) * r + 4 * math.sin(t * .9 + i),
              math.sin(a) * r * .92 +
                  26 * ramp(v, _at + .1, 1) +
                  4 * math.cos(t * .7 + i),
            ),
        1.2 + 2.6 * noise(i, 73) * (1 - .4 * fly),
        fillOf(
          (i % 4 == 0 ? const Color(0xFF9BE0D4) : const Color(0xFFFFDD8F))
              .withValues(
                alpha: fade * hit * (.45 + .55 * math.sin(t * 2 + i).abs()),
              ),
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => false;
}
