import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../store/app_store.dart';
import 'badge.dart';

/// The keeper of the light: rank, today's three small things, this week's
/// storm, and what came back.
class KeeperPage extends StatelessWidget {
  const KeeperPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.c;
    final rank = store.rank, next = rank.next;
    final storm = store.storm;
    final sections = <Widget>[
      Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              child: Text(tr('Keeper'), style: Type.title),
            ),
          ),
          Press(
            label: trn(store.coins, '{n} coin. Shop', '{n} coins. Shop'),
            onTap: () => unawaited(context.push('/shop')),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: ShapeDecoration(
                color: c.surface,
                shape: const StadiumBorder(),
              ),
              child: Row(
                spacing: 8,
                children: [
                  Icon(Ic.coins, size: 21, color: c.lightText),
                  CountTo(
                    store.coins.toDouble(),
                    format: (v) => number(v.round()),
                    style: Type.strong,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Press(
        label: tr('{rank}. {about} See all ranks', {
          'rank': rank.label,
          'about': rank.about,
        }),
        scale: .98,
        onTap: () => unawaited(_ranks(context, store)),
        child: Column(
          children: [
            RankBadge(rank, size: 190, frame: store.equipped(ShopSlot.frame)),
            Text(rank.label, style: Type.title, textAlign: TextAlign.center),
            const SizedBox(height: 2),
            Text(
              rank.about,
              textAlign: TextAlign.center,
              style: Type.body.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (next != null) ...[
        Meter(value: (store.xp - rank.xp) / (next.xp - rank.xp)),
        const SizedBox(height: 6),
        Text(
          tr('{n} XP to {rank}', {
            'n': number(next.xp - store.xp),
            'rank': next.label,
          }),
          style: Type.small.copyWith(color: c.muted),
        ),
      ] else
        Text(
          tr('{n} XP. There is no higher rank; the coast is yours.', {
            'n': number(store.xp),
          }),
          style: Type.small.copyWith(color: c.muted),
        ),
      Heading(tr('Today, if you like')),
      Rows([for (final q in store.quests) _QuestRow(store, q)]),
      if (storm != null) ...[
        Heading(tr('This week’s storm')),
        StormPanel(storm: storm, broken: store.stormsBroken),
      ],
      Heading(tr('Back on the coast')),
      Panel(
        onTap: () => unawaited(context.push('/collection')),
        label: tr('{n} of {of} are back. See them', {
          'n': store.returned.length,
          'of': Returned.values.length,
        }),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('{n} of {of} are back', {
                  'n': store.returned.length,
                  'of': Returned.values.length,
                }),
                style: Type.strong,
              ),
            ),
            Icon(Ic.forward, size: 18, color: c.muted),
          ],
        ),
      ),
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          for (final (i, w) in sections.indexed) Appear(index: i, child: w),
        ],
      ),
    );
  }

  Future<void> _ranks(BuildContext context, AppStore store) => showPanel<void>(
    context,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Eight ranks'), style: Type.title),
        const SizedBox(height: 4),
        Text(
          tr('A rank never drops.'),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 12),
        for (final r in Rank.values)
          NavRow(
            leading: RankBadge(r, size: 58, lit: store.rank.index >= r.index),
            title: r.label,
            sub: store.rank.index >= r.index
                ? r.about
                : tr('{n} XP', {'n': number(r.xp)}),
            onTap: null,
            done: store.rank.index >= r.index,
          ),
        const SizedBox(height: 12),
        Note(
          tr(
            'XP comes from riding out cravings, looking at slips honestly, lessons, plans and check-ins. There is a daily limit, so more is never better than calm.',
          ),
        ),
      ],
    ),
  );
}

class _QuestRow extends StatelessWidget {
  const _QuestRow(this.store, this.q);
  final AppStore store;
  final Quest q;

  @override
  Widget build(BuildContext context) {
    final done = store.questDone(q), c = context.c;
    return NavRow(
      title: q.label,
      leading: AnimatedContainer(
        duration: Motion.of(context, Motion.base),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? c.sea : Colors.transparent,
          border: Border.all(color: done ? c.sea : c.line, width: 2),
        ),
        child: AnimatedScale(
          scale: done ? 1 : 0,
          duration: Motion.of(context, Motion.base),
          curve: Motion.settle,
          child: Icon(Ic.check, size: 17, color: c.onSea),
        ),
      ),
      trailing: done || q.route == null
          ? const SizedBox()
          : Icon(Ic.forward, size: 18, color: c.muted),
      onTap: done
          ? null
          : () {
              if (q.route != null) {
                unawaited(context.push(q.route!));
              } else {
                feelDone();
                unawaited(store.doQuest(q));
              }
            },
    );
  }
}

/// A storm front that shrinks with every craving ridden out.
class StormPanel extends StatefulWidget {
  const StormPanel({super.key, required this.storm, required this.broken});
  final WeeklyStorm storm;
  final int broken;
  @override
  State<StormPanel> createState() => _StormPanelState();
}

class _StormPanelState extends State<StormPanel>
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
  Widget build(BuildContext context) {
    final s = widget.storm, c = context.c;
    final name = s.trigger == null
        ? tr('Unnamed storm')
        : tr('The {trigger} storm', {'trigger': s.trigger!.inText});
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: c.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Glide(
              from: 1,
              value: s.broken ? 0 : math.max(.18, s.left),
              duration: Motion.scene,
              builder: (_, v, _) => CustomPaint(
                size: const Size(double.infinity, 132),
                painter: _StormArt(_clock, v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(name, style: Type.heading),
                  Text(
                    s.broken
                        ? tr('Broken up. Clear sky until Monday.')
                        : s.trigger == null
                        ? trn(
                            s.strength - s.hits,
                            '{n} more craving ridden out and it breaks up.',
                            '{n} more cravings ridden out and it breaks up.',
                          )
                        : trn(
                            s.strength - s.hits,
                            'It weakens each time you ride out a craving from {trigger}. {n} more to go.',
                            'It weakens each time you ride out a craving from {trigger}. {n} more to go.',
                            {'trigger': s.trigger!.inText},
                          ),
                    style: Type.body.copyWith(color: c.muted),
                  ),
                  Row(
                    spacing: 6,
                    children: [
                      for (var i = 0; i < s.strength; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: Motion.slow,
                            height: 8,
                            decoration: ShapeDecoration(
                              color: i < s.hits ? c.light : c.raised,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (!s.broken)
                    Text(
                      tr('If it is still here on Sunday, it simply moves on.'),
                      style: Type.small.copyWith(color: c.muted),
                    )
                  else if (widget.broken > 1)
                    Text(
                      trn(
                        widget.broken,
                        '{n} storm so far.',
                        '{n} storms so far.',
                      ),
                      style: Type.small.copyWith(color: c.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StormArt extends CustomPainter {
  _StormArt(this.clock, this.force) : super(repaint: clock);
  final SceneClock clock;
  final double force;

  @override
  void paint(Canvas c, Size s) {
    final t = clock.time;
    c
      ..save()
      ..clipRect(Offset.zero & s)
      ..drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              mix(const Color(0xFF245A78), const Color(0xFF223449), force),
              mix(const Color(0xFFF0B987), const Color(0xFF5B7488), force),
            ],
          ).createShader(Offset.zero & s),
      );
    if (force > .05) {
      // Rain first, then the cloud that carries it.
      for (var i = 0; i < 46 * force; i++) {
        final u = (t * (.9 + noise(i, 4) * .5) + noise(i, 5)) % 1.0;
        final x = s.width * (.18 + .7 * noise(i, 6)) - 14 * u;
        final y = 50 + (s.height - 66) * u;
        c.drawLine(
          Offset(x, y),
          Offset(x - 4, y + 11),
          lineOf(const Color(0x99BFD6E4), 1.5),
        );
      }
      // Three banks of cloud, the nearest darkest, each one closed shape.
      final wide = s.width * (.2 + .34 * force);
      for (final (layer, color) in const [
        (0, Color(0xFF7D9BB3)),
        (1, Color(0xFF58758F)),
        (2, Color(0xFF3A5269)),
      ]) {
        final y = 26.0 + layer * 13, half = wide * (1 - layer * .1);
        final cloud = Path()
          ..addRRect(
            RRect.fromLTRBR(
              s.width / 2 - half,
              y - 6,
              s.width / 2 + half,
              y + 16,
              const Radius.circular(11),
            ),
          );
        for (var i = 0; i < 7; i++) {
          final f = (i + .5) / 7 * 2 - 1;
          final r =
              (15 + 13 * noise(i, layer + 9)) *
              (.5 + .5 * force) *
              (1.15 - f * f * .6);
          cloud.addOval(
            Rect.fromCircle(
              center: Offset(
                s.width / 2 + f * half * .86 + 3 * math.sin(t * .4 + i + layer),
                y - 2 + 1.5 * math.sin(t * .6 + i * 2),
              ),
              radius: r,
            ),
          );
        }
        c.drawPath(cloud, fillOf(color));
      }
      final flash = math.max(0.0, math.sin(t * .8) - .985) / .015 * force;
      if (flash > 0) {
        c.drawPath(
          poly([
            s.width / 2 + 6,
            58,
            s.width / 2 - 8,
            82,
            s.width / 2 + 2,
            82,
            s.width / 2 - 6,
            106,
            s.width / 2 + 16,
            76,
            s.width / 2 + 6,
            76,
            s.width / 2 + 14,
            58,
          ]),
          fillOf(const Color(0xFFFFE9B0).withValues(alpha: flash)),
        );
      }
    } else {
      (Glows()..add(
            Offset(s.width / 2, s.height - 26),
            90,
            const Color(0xCCFFD98A),
          ))
          .paint(c);
      c.drawCircle(
        Offset(s.width / 2, s.height - 26),
        24,
        fillOf(const Color(0xFFFFE7B0)),
      );
    }
    for (var i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, s.height);
      for (var x = 0.0; x <= s.width + 6; x += 6) {
        p.lineTo(
          x,
          s.height -
              22 +
              i * 8 +
              (1.5 + 4 * force) * math.sin(x * .035 + t * (1 + i * .3) + i * 2),
        );
      }
      p.lineTo(s.width, s.height);
      c.drawPath(
        p,
        fillOf(mix(const Color(0xFF3B8290), const Color(0xFF1C4152), i / 3)),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_StormArt old) => old.force != force;
}
