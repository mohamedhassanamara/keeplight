import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/share.dart';
import '../../domain/time.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';
import '../companion/gale.dart';
import '../today/share_panel.dart';

/// Less than a minute: what happened, what was missing, one change to the
/// plan. The slip is stored after the first step; the rest is optional.
class SlipPage extends StatefulWidget {
  const SlipPage({super.key, this.eventId, this.fromSos = false});

  /// A slip that was logged before and gets its minute now.
  final int? eventId;
  final bool fromSos;

  @override
  State<SlipPage> createState() => _SlipPageState();
}

class _SlipPageState extends State<SlipPage> {
  int _step = 0;
  int _count = 1;
  late int _at = context.read<AppStore>().now;
  Trigger? _trigger;
  Countermeasure? _missing;
  final _then = TextEditingController();
  CravingEvent? _event;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    final e = store.events.where((e) => e.id == widget.eventId).firstOrNull;
    if (e != null) {
      _event = e;
      _trigger = e.trigger;
      _count = e.cigarettes;
      _at = e.at;
      _step = e.trigger == null ? 0 : 1;
    }
  }

  @override
  void dispose() {
    _then.dispose();
    super.dispose();
  }

  Future<void> _log() async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = context.read<AppStore>();
    final old = _event;
    if (old == null) {
      _event = await store.logEvent(
        CravingEvent(
          type: EventType.slip,
          at: _at,
          cigarettes: _count,
          trigger: _trigger,
          source: widget.fromSos ? EventSource.sos : EventSource.manual,
          outcome: widget.fromSos ? Outcome.smoked : null,
        ),
      );
    } else {
      _event = old.copyWith(trigger: _trigger);
      await store.updateEvent(_event!);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _step = 1;
      });
    }
  }

  void _toPlan(Countermeasure m) {
    final store = context.read<AppStore>();
    _missing = m;
    _then.text = m.thenText.isNotEmpty
        ? m.thenText
        : store.planFor(_trigger)?.thenText ??
              (_trigger ?? Trigger.other).thenTexts.first;
    setState(() => _step = 2);
  }

  Future<void> _finish({required bool plan}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = context.read<AppStore>();
    await store.updateEvent(
      _event!.copyWith(missing: _missing ?? Countermeasure.other),
      reflected: true,
    );
    final words = _then.text.trim();
    if (plan && words.isNotEmpty) {
      final t = _trigger ?? Trigger.other;
      final old = store.planFor(t);
      await store.savePlan(
        IfThenPlan(
          id: old?.id,
          trigger: t,
          ifText: old?.ifText ?? t.ifText,
          thenText: words,
          updatedAt: store.now,
        ),
      );
    }
    feelDone();
    if (mounted) {
      setState(() {
        _busy = false;
        _step = 3;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_step) {
      0 => _what(),
      1 => _miss(),
      2 => _change(),
      _ => _after(),
    };
    return SubPage(
      close: true,
      bottom: switch (_step) {
        0 => LampButton(tr('Next'), onTap: _busy ? null : _log),
        2 => LampButton(
          tr('Change my plan'),
          onTap: _busy ? null : () => unawaited(_finish(plan: true)),
        ),
        3 => LampButton(tr('Back to the coast'), onTap: () => context.go('/')),
        _ => null,
      },
      children: [
        Swap(
          child: Column(
            key: ValueKey(_step),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: body,
          ),
        ),
      ],
    );
  }

  Widget _title(String text, [String? sub]) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(text, style: Type.title),
        ),
        if (sub != null)
          Text(sub, style: Type.body.copyWith(color: context.c.muted)),
      ],
    ),
  );

  List<Widget> _what() {
    final store = context.read<AppStore>();
    final now = store.now;
    final times = [
      (tr('Just now'), now),
      (tr('An hour or two ago'), now - 90 * minuteMs),
      (
        tr('Earlier today'),
        startOfLocalDay(now) + (now - startOfLocalDay(now)) ~/ 2,
      ),
      (tr('Yesterday'), now - dayMs),
    ];
    return [
      _title(
        tr('What happened?'),
        tr('Thank you for writing it down. That is the hard part.'),
      ),
      if (_event == null) ...[
        Panel(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  trn(_count, '{n} cigarette', '{n} cigarettes'),
                  style: Type.strong,
                ),
              ),
              IconTap(
                Ic.minus,
                label: tr('Fewer'),
                onTap: _count > 1 ? () => setState(() => _count--) : null,
              ),
              IconTap(
                Ic.plus,
                label: tr('More'),
                onTap: _count < 60 ? () => setState(() => _count++) : null,
              ),
            ],
          ),
        ),
        Heading(tr('When?')),
        Choices(
          values: [for (var i = 0; i < times.length; i++) i],
          label: (i) => times[i].$1,
          selected: times.indexWhere((t) => (t.$2 - _at).abs() < 5000),
          onPick: (i) => setState(() => _at = times[i].$2),
        ),
      ],
      Heading(tr('What was going on?')),
      Choices(
        values: Trigger.values,
        label: (t) => t.label,
        icon: (t) => t.icon,
        selected: _trigger,
        onPick: (t) => setState(() => _trigger = t),
      ),
    ];
  }

  List<Widget> _miss() => [
    _title(
      tr('What was missing in that moment?'),
      tr('Not who was to blame. What would have helped.'),
    ),
    for (final m in Countermeasure.values)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftButton(m.label, onTap: () => _toPlan(m)),
      ),
  ];

  List<Widget> _change() {
    final t = _trigger ?? Trigger.other;
    final old = context.read<AppStore>().planFor(t);
    return [
      _title(tr('One small change'), tr('So the next one meets a plan.')),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text('${old?.ifText ?? t.ifText},', style: Type.heading),
            Text(
              tr('I will'),
              style: Type.body.copyWith(color: context.c.muted),
            ),
            Semantics(
              container: true,
              child: TextField(
                controller: _then,
                style: Type.strong,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.none,
                decoration: InputDecoration(hintText: t.thenTexts.first),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Choices(
        values: t.thenTexts,
        label: (s) => s,
        selected: _then.text,
        onPick: (s) => setState(() => _then.text = s),
      ),
      const SizedBox(height: 8),
      TextAction(
        tr('Keep my plan as it is'),
        onTap: () => unawaited(_finish(plan: false)),
      ),
    ];
  }

  List<Widget> _after() {
    final store = context.watch<AppStore>();
    final s = store.standing;
    final next = store.next;
    return [
      const Center(child: Gale(size: 120, mood: GaleMood.encouraging)),
      const SizedBox(height: 12),
      _title(tr('That was honest, and it is done.')),
      Rows([
        if (s.smokeFreeDays > 0)
          NavRow(
            icon: Ic.calendar,
            title: trn(
              s.smokeFreeDays,
              '{n} smoke-free day',
              '{n} smoke-free days',
            ),
            sub: tr('Still yours. They never go down.'),
            onTap: null,
          ),
        if (s.started && store.share.helps && !s.smokingAgain)
          NavRow(
            icon: Ic.target,
            title: tr('Still {percent} smoke-free', {
              'percent': percent(store.share.shown),
            }),
            sub: switch (store.share) {
              Share(:final pullEnds?) => pullText(pullEnds, store.now),
              Share(:final thisWeek) when thisWeek >= Share.freePerWeek =>
                closeText(),
              _ => tr('Compared with what you smoked before.'),
            },
            onTap: null,
          ),
        NavRow(
          icon: Ic.lighthouse,
          title: trn(store.lanterns, '{n} lantern', '{n} lanterns'),
          sub: tr('All of them are lit.'),
          onTap: null,
        ),
        if (next != null && s.started)
          NavRow(
            icon: Ic.journey,
            title: tr('The places you reached stay reached'),
            sub: tr(
              'The next one counts from your last cigarette, because your body starts from there.',
            ),
            onTap: null,
          ),
      ]),
      const SizedBox(height: 16),
      if (s.smokingAgain)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(tr('Shall we pick a new start?'), style: Type.heading),
              Text(
                tr(
                  'It has been a rough week. A fresh date can help, and a pharmacist or doctor can too. Everything here stays.',
                ),
                style: Type.body.copyWith(color: context.c.muted),
              ),
              SoftButton(
                tr('Choose a new date'),
                onTap: () => unawaited(context.push('/newdate')),
              ),
            ],
          ),
        )
      else
        Note(
          tr(
            'Some mist hangs over the coast for a day or two. It clears by itself.',
          ),
          icon: Ic.cloud,
        ),
    ];
  }
}
