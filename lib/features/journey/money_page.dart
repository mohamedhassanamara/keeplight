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
import '../../domain/format.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';

/// What the money that stayed is becoming.
class MoneyPage extends StatelessWidget {
  const MoneyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.standing;
    final set = store.settings;
    final c = context.c;
    final goal = store.goal;
    final perDay = set.cigsPerPack > 0
        ? set.cigsPerDay * set.packPrice / set.cigsPerPack
        : 0.0;
    final reached = store.wishes.where((w) => w.reachedAt != null).toList();
    final later = store.wishes
        .where((w) => w.reachedAt == null && w.id != goal?.id)
        .toList();
    if (set.packPrice <= 0) {
      return SubPage(
        title: tr('Savings'),
        children: [
          Empty(
            art: const Jar(fill: 0, size: 180),
            title: tr('What does a pack cost?'),
            body: tr(
              'With the price, this page can show what stays in your pocket.',
            ),
            action: tr('Add the price'),
            onAction: () => unawaited(context.push('/settings')),
          ),
        ],
      );
    }
    final fill = goal == null
        ? .0
        : (s.moneySaved / goal.price).clamp(0.0, 1.0);
    final days = goal == null || perDay <= 0
        ? null
        : ((goal.price - s.moneySaved) / perDay).ceil();
    return SubPage(
      title: goal?.title ?? tr('Savings'),
      children: [
        Center(child: Jar(fill: fill, size: 230)),
        const SizedBox(height: 12),
        Center(
          child: CountTo(
            s.moneySaved,
            from: 0,
            format: (v) => money(v, set.currency),
            style: Type.huge.copyWith(fontSize: 56),
          ),
        ),
        Center(
          child: Text(
            goal == null
                ? tr('not spent so far, as an estimate')
                : tr('of {price}, as an estimate', {
                    'price': money(goal.price, set.currency),
                  }),
            style: Type.body.copyWith(color: c.muted),
          ),
        ),
        const SizedBox(height: 20),
        if (goal != null && days != null && days > 0)
          Panel(
            child: Text(
              s.started
                  ? trn(
                      days,
                      'About {n} day to go at your old pace of {rate} a day.',
                      'About {n} days to go at your old pace of {rate} a day.',
                      {'rate': money(perDay, set.currency, cents: true)},
                    )
                  : trn(
                      days,
                      'About {n} day after you start.',
                      'About {n} days after you start.',
                    ),
              style: Type.strong,
            ),
          ),
        const SizedBox(height: 12),
        SoftButton(
          store.wishes.isEmpty
              ? tr('Name something to save for')
              : tr('Add another'),
          icon: Ic.plus,
          onTap: () => unawaited(
            showPanel<void>(context, builder: (_) => const _AddGoal()),
          ),
        ),
        if (goal != null || later.isNotEmpty) ...[
          Heading(tr('Goals')),
          Rows([
            for (final w in [?goal, ...later]) _row(context, store, w),
          ]),
        ],
        if (reached.isNotEmpty) ...[
          Heading(tr('Reached')),
          Rows([for (final w in reached) _row(context, store, w)]),
        ],
        const SizedBox(height: 20),
        Note(
          tr(
            'The estimate: what you used to spend, minus the cigarettes you logged. It never goes below zero.',
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, AppStore store, WishItem w) => NavRow(
    title: w.title,
    sub: w.reachedAt == null
        ? money(w.price, store.settings.currency)
        : tr('{price}, on {date}', {
            'price': money(w.price, store.settings.currency),
            'date': dateText(w.reachedAt!),
          }),
    icon: w.reachedAt == null ? Ic.goal : Ic.check,
    onTap: null,
    trailing: IconTap(
      Ic.trash,
      label: tr('Remove {name}', {'name': w.title}),
      color: context.c.muted,
      onTap: () async {
        final yes = await confirm(
          context,
          title: tr('Remove “{name}”?', {'name': w.title}),
          body: tr('The money you did not spend stays counted.'),
          yes: tr('Remove'),
        );
        if (yes) await store.removeWish(w.id);
      },
    ),
  );
}

class _AddGoal extends StatefulWidget {
  const _AddGoal();
  @override
  State<_AddGoal> createState() => _AddGoalState();
}

class _AddGoalState extends State<_AddGoal> {
  final _name = TextEditingController(), _price = TextEditingController();

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _price.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = parseDecimal(_price.text);
    final ok = _name.text.trim().isNotEmpty && price != null && price > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(tr('What would you like?'), style: Type.title),
        Semantics(
          container: true,
          child: TextField(
            controller: _name,
            autofocus: true,
            maxLength: 40,
            style: Type.strong,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr('Train to see my sister'),
              counterText: '',
            ),
          ),
        ),
        Semantics(
          container: true,
          child: TextField(
            controller: _price,
            style: Type.strong,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: tr('Price'),
              suffixText: context.read<AppStore>().settings.currency,
            ),
          ),
        ),
        LampButton(
          tr('Save for this'),
          onTap: !ok
              ? null
              : () {
                  unawaited(
                    context.read<AppStore>().addWish(_name.text.trim(), price),
                  );
                  feelDone();
                  Navigator.pop(context);
                },
        ),
      ],
    );
  }
}

/// A glass jar that fills with light.
class Jar extends StatefulWidget {
  const Jar({super.key, required this.fill, this.size = 200});
  final double fill;
  final double size;
  @override
  State<Jar> createState() => _JarState();
}

class _JarState extends State<Jar> with SingleTickerProviderStateMixin {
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
  Widget build(BuildContext context) => Semantics(
    label: tr('A jar, {percent} full', {
      'percent': '${(widget.fill * 100).round()}%',
    }),
    child: Glide(
      from: 0,
      value: widget.fill,
      duration: Motion.scene,
      builder: (_, v, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _JarPainter(_clock, v, context.c),
      ),
    ),
  );
}

class _JarPainter extends CustomPainter {
  _JarPainter(this.clock, this.fill, this.c) : super(repaint: clock);
  final SceneClock clock;
  final double fill;
  final Palette c;

  @override
  void paint(Canvas canvas, Size s) {
    final t = clock.time;
    canvas.scale(s.width / 200);
    final glass = RRect.fromLTRBAndCorners(
      38,
      44,
      162,
      190,
      topLeft: const Radius.circular(26),
      topRight: const Radius.circular(26),
      bottomLeft: const Radius.circular(34),
      bottomRight: const Radius.circular(34),
    );
    if (fill > .01) {
      (Glows()..add(
            const Offset(100, 130),
            120,
            c.light.withValues(alpha: (c.dark ? .28 : .4) * fill),
          ))
          .paint(canvas);
    }
    canvas
      ..drawRRect(glass, fillOf(c.surface))
      ..save()
      ..clipRRect(glass);
    final y = 190 - 138 * fill;
    for (var i = 0; i < 2; i++) {
      final p = Path()..moveTo(30, 200);
      for (var x = 30.0; x <= 170; x += 5) {
        p.lineTo(
          x,
          y +
              3 * math.sin(x * .07 + t * (1.1 + i * .4) + i * 2) -
              (i == 0 ? 4 : 0),
        );
      }
      p
        ..lineTo(170, 200)
        ..close();
      if (fill > .005) {
        canvas.drawPath(
          p,
          fillOf(i == 0 ? c.light.withValues(alpha: .5) : c.light),
        );
      }
    }
    if (fill > .04) {
      for (var i = 0; i < 9; i++) {
        final u = (t * .12 + noise(i, 3)) % 1.0;
        canvas.drawCircle(
          Offset(
            50 + 100 * noise(i, 5) + 3 * math.sin(t + i),
            188 - (188 - y) * u,
          ),
          1.6 + 2 * noise(i, 7),
          fillOf(
            const Color(0xFFFFF3D0)
                .withValues(alpha: .8 * math.sin(u * math.pi)),
          ),
        );
      }
    }
    canvas
      ..restore()
      ..drawRRect(glass, lineOf(c.line, 4))
      ..drawLine(
        const Offset(52, 74),
        const Offset(52, 140),
        lineOf(Colors.white.withValues(alpha: .28), 5),
      )
      ..drawRRect(
        RRect.fromLTRBR(52, 24, 148, 46, const Radius.circular(7)),
        fillOf(const Color(0xFFB98E5F)),
      )
      ..drawLine(
        const Offset(58, 35),
        const Offset(142, 35),
        lineOf(const Color(0xFF8F6A42), 2.5),
      );
  }

  @override
  bool shouldRepaint(_JarPainter old) => old.fill != fill || old.c != c;
}
