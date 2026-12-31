import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../domain/standing.dart';
import '../../domain/time.dart';
import '../../store/app_store.dart';
import '../coast/coast.dart';
import '../companion/gale.dart';
import 'log_panel.dart';
import 'next_action.dart';
import 'share_panel.dart';

/// How am I doing, and what should I do now. Everything else is one level
/// down.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.c;
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    onTap: () => unawaited(context.push('/coast')),
                    child: LayoutBuilder(
                      builder: (context, view) => CoastView(
                        state: store.coast,
                        horizon: _horizon(
                          box.biggest,
                          view.biggest,
                          MediaQuery.paddingOf(context).top,
                        ),
                      ),
                    ),
                  ),
                ),
                // The panel's round shoulders.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: 26,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.ground,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(26),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: MediaQuery.paddingOf(context).top + 4,
                  end: 14,
                  child: Row(
                    spacing: 8,
                    children: [
                      IconTap(
                        Ic.expand,
                        label: tr('See the whole coast'),
                        filled: true,
                        onTap: () => unawaited(context.push('/coast')),
                      ),
                      IconTap(
                        Ic.plan,
                        label: tr('My plan'),
                        filled: true,
                        onTap: () => unawaited(context.push('/plan')),
                      ),
                      IconTap(
                        Ic.settings,
                        label: tr('Settings'),
                        filled: true,
                        onTap: () => unawaited(context.push('/settings')),
                      ),
                    ],
                  ),
                ),
                if (store.flag('gale'))
                  PositionedDirectional(
                    start: 14,
                    end: 90,
                    bottom: 6,
                    top: MediaQuery.paddingOf(context).top + 56,
                    child: _GaleSays(store: store),
                  ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * .68),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Standing(store: store),
                  const SizedBox(height: 18),
                  _Next(action: nextAction(store)),
                  const SizedBox(height: 12),
                  LampButton(
                    tr('I have a craving'),
                    icon: Ic.lighthouse,
                    onTap: () => unawaited(context.push('/sos')),
                  ),
                  Center(
                    child: TextAction(
                      tr('Something already happened'),
                      onTap: () => unawaited(showLogPanel(context)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The lamp stands clear of the notch and the buttons, the shore clear of
  /// the panel.
  static double _horizon(Size page, Size view, double top) {
    final usual = page.height > 700 ? .66 : .72;
    final lampUp = -CoastPainter.lamp.dy * view.width / 390;
    final clear = (top + 76 + lampUp) / math.max(1, view.height);
    return clear.clamp(usual, math.max(usual, .78));
  }
}

class _GaleSays extends StatefulWidget {
  const _GaleSays({required this.store});
  final AppStore store;
  @override
  State<_GaleSays> createState() => _GaleSaysState();
}

class _GaleSaysState extends State<_GaleSays> {
  bool _open = true, _poked = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final line = s.galeLine;
    final hour = sceneHour();
    final last = s.events.firstOrNull;
    final mood = _poked
        ? GaleMood.encouraging
        : s.moments.isNotEmpty ||
              (last != null && !last.isSlip && s.now - last.at < hourMs)
        ? GaleMood.proud
        : hour < 6 || hour >= 23
        ? GaleMood.sleepy
        : s.riskSoon() != null || s.phase == Phase.before
        ? GaleMood.curious
        : GaleMood.idle;
    return LayoutBuilder(
      builder: (context, room) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Gale(
            size: 84,
            mood: mood,
            outfit: s.equipped(ShopSlot.outfit),
            onTap: () {
              setState(() {
                _open = !_open || line == null;
                _poked = true;
              });
              _timer?.cancel();
              _timer = Timer(const Duration(seconds: 2), () {
                if (mounted) setState(() => _poked = false);
              });
            },
          ),
          Flexible(
            child: AnimatedScale(
              // No bubble where it would cover the buttons above.
              scale: _open && line != null && room.maxHeight > 124 ? 1 : 0,
              alignment: AlignmentDirectional.bottomStart.resolve(
                Directionality.of(context),
              ),
              duration: Motion.of(context, Motion.base),
              curve: _open ? Motion.settle : Motion.leave,
              child: Container(
                margin: const EdgeInsets.only(bottom: 34),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
                  maxScaleFactor: 1.25,
                  child: Swap(
                    child: Text(
                      line ?? '',
                      key: ValueKey(line),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: Type.small,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Standing extends StatelessWidget {
  const _Standing({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final s = store.standing;
    final c = context.c;
    final muted = Type.body.copyWith(color: c.muted);
    if (!s.started) {
      final left = s.quitAt - s.now;
      final days = (left / dayMs).ceil();
      return _Big(
        value: left < dayMs ? (left / hourMs).ceil() : days,
        unit: left < dayMs
            ? trn(
                (left / hourMs).ceil(),
                'hour until you start',
                'hours until you start',
              )
            : trn(days, 'day until you start', 'days until you start'),
        sub: Text(longDate(s.quitAt), style: muted),
      );
    }
    // The first 24 hours are counted in hours, also past midnight.
    if (s.smokeFreeDays == 0 ||
        (s.runMs < dayMs && s.lastSlipAt == null && store.quits.length < 2)) {
      return _FirstDay(run: s);
    }
    final share = store.share;
    final since = Text(
      s.lastSlipAt == null
          ? tr('since {date}', {'date': dateText(s.quitAt)})
          : tr('{span} since the last one', {'span': spanText(s.runMs)}),
      style: muted,
    );
    final big = _Big(
      value: s.smokeFreeDays,
      unit: trn(s.smokeFreeDays, 'smoke-free day', 'smoke-free days'),
      sub: share.helps && !s.smokingAgain
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Flexible(
                      child: Text(
                        tr('{percent} smoke-free', {
                          'percent': percent(share.shown),
                        }),
                        style: Type.strong,
                      ),
                    ),
                    Icon(Ic.info, size: 16, color: c.muted),
                  ],
                ),
                since,
              ],
            )
          : since,
    );
    return MergeSemantics(
      child: Press(
        onTap: () => unawaited(showSharePanel(context)),
        hint: tr('Explains the percentage'),
        child: big,
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.unit, required this.sub});
  final int value;
  final String unit;
  final Widget sub;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 16,
      children: [
        Flexible(
          flex: 0,
          child: FittedBox(
            child: CountTo(
              value.toDouble(),
              from: math.max(0, value - 6).toDouble(),
              format: (v) => number(v.round()),
              style: Type.huge,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(unit, style: Type.heading),
              sub,
            ],
          ),
        ),
      ],
    ),
  );
}

/// On the first day the hours are what matters, so they are what is shown.
class _FirstDay extends StatefulWidget {
  const _FirstDay({required this.run});
  final Standing run;
  @override
  State<_FirstDay> createState() => _FirstDayState();
}

class _FirstDayState extends State<_FirstDay> {
  late final _t = Timer.periodic(const Duration(seconds: 1), (_) {
    if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _t.isActive;
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = math.max(
      0,
      DateTime.now().millisecondsSinceEpoch - widget.run.runStart,
    );
    final p = splitDuration(ms);
    final hours = ms ~/ hourMs;
    return _Big(
      value: hours > 0 ? hours : p.minutes,
      unit: hours > 0
          ? trn(hours, 'hour smoke-free', 'hours smoke-free')
          : trn(p.minutes, 'minute smoke-free', 'minutes smoke-free'),
      sub: Text(
        hours > 0
            ? tr('and {m} min {s} s', {'m': p.minutes, 's': p.seconds})
            : tr('and {s} s', {'s': p.seconds}),
        style: Type.body.copyWith(
          color: context.c.muted,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _Next extends StatelessWidget {
  const _Next({required this.action});
  final NextAction action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: action.route == null
          ? null
          : () => unawaited(
              action.route == '/keeper'
                  ? Future.sync(() => context.go('/keeper'))
                  : context.push(action.route!),
            ),
      label: '${action.title}. ${action.sub}',
      child: Swap(
        alignment: Alignment.centerLeft,
        child: Row(
          key: ValueKey(action.title),
          spacing: 14,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.raised,
              ),
              child: Icon(action.icon, size: 23, color: c.text),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    action.title,
                    style: Type.strong,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    action.sub,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Type.small.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
            if (action.route != null)
              Icon(Ic.forward, size: 18, color: c.muted),
          ],
        ),
      ),
    );
  }
}
