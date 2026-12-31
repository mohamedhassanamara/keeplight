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
import '../../domain/forecast.dart';
import '../../domain/game.dart';
import '../../domain/insights.dart';
import '../../store/app_store.dart';
import '../companion/gale.dart';
import '../today/share_panel.dart';
import 'charts.dart';

/// What the logged cravings say, in things a person can act on.
class PatternsPage extends StatelessWidget {
  const PatternsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final events = store.events;
    final triggers = countBy(events, (e) => e.trigger);
    final places = countBy(events, (e) => e.place);
    final days = strengthByDay(events, store.now, 28);
    final rated = days.where((d) => d.average != null).length;
    final helped = toolRecords(store.toolUses).where((r) => r.known).toList()
      ..sort((a, b) => b.rate.compareTo(a.rate));
    final f = store.forecast;
    final sections = <Widget>[
      Semantics(
        container: true,
        header: true,
        child: Text(tr('Patterns'), style: Type.title),
      ),
      const SizedBox(height: 16),
      if (events.isEmpty)
        Empty(
          art: const Gale(size: 120, mood: GaleMood.curious),
          title: tr('Nothing to see yet, and that is fine'),
          body: tr(
            'Each time you use SOS or note a craving, this page learns when and where they come.',
          ),
        )
      else ...[
        ForecastPanel(f),
        if (store.standing.started) ...[
          const SizedBox(height: 12),
          const Panel(child: ShareText()),
        ],
        const SizedBox(height: 12),
        Rows([
          NavRow(
            icon: Ic.calendar,
            title: tr('Your week, in a minute'),
            onTap: () => unawaited(context.push('/week')),
          ),
          NavRow(
            icon: Ic.note,
            title: tr('Everything you logged'),
            sub: trn(events.length, '{n} entry', '{n} entries'),
            onTap: () => unawaited(context.push('/history')),
          ),
        ]),
        if (events.length >= minForPattern) ...[
          Heading(tr('When they come')),
          Panel(
            child: HoursChart(
              perHour(events),
              risky: {
                for (final w in f.windows) ...{w.hour, (w.hour + 1) % 24},
              },
            ),
          ),
        ],
        if (rated >= 3) ...[
          Heading(tr('How strong they are')),
          Panel(child: StrengthChart(days)),
        ],
        if (events.length - triggers.unknown >= minForPattern) ...[
          Heading(tr('What sets them off')),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (t, n) in triggers.counts.take(5))
                  CountRow(
                    icon: t.icon,
                    label: t.label,
                    value: n,
                    of: triggers.counts.first.$2,
                  ),
                if (store.planFor(triggers.counts.first.$1) == null) ...[
                  const SizedBox(height: 10),
                  SoftButton(
                    tr('Write a plan for the first one'),
                    icon: Ic.plan,
                    onTap: () => unawaited(
                      context.push(
                        '/plan/edit?trigger=${triggers.counts.first.$1.id}',
                      ),
                    ),
                  ),
                ],
                if (triggers.unknown > 0)
                  _Small(
                    trn(
                      triggers.unknown,
                      '{n} entry has no trigger noted.',
                      '{n} entries have no trigger noted.',
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (events.length - places.unknown >= minForPattern) ...[
          Heading(tr('Where')),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (p, n) in places.counts.take(5))
                  CountRow(
                    icon: p.icon,
                    label: p.label,
                    value: n,
                    of: places.counts.first.$2,
                  ),
                if (places.unknown > 0)
                  _Small(
                    trn(
                      places.unknown,
                      '{n} entry has no place noted.',
                      '{n} entries have no place noted.',
                    ),
                  ),
              ],
            ),
          ),
        ],
        Heading(tr('What helps you')),
        if (helped.isEmpty)
          Note(
            tr(
              'After you have used something in SOS five times, you can see here how often the craving was weaker or gone afterwards.',
            ),
          )
        else
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in helped)
                  CountRow(
                    icon: r.tool.icon,
                    label: r.tool.label,
                    value: r.helped,
                    of: r.uses,
                    color: context.c.sea,
                    text: tr('{n} of {of}', {'n': r.helped, 'of': r.uses}),
                  ),
                _Small(
                  tr(
                    'How often the craving was weaker or gone afterwards. It may have passed by itself too.',
                  ),
                ),
              ],
            ),
          ),
        if (events.length < minForPattern)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Note(
              tr(
                'With a few more entries you will also see hours and triggers.',
              ),
            ),
          ),
      ],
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
}

class _Small extends StatelessWidget {
  const _Small(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(text, style: Type.small.copyWith(color: context.c.muted)),
  );
}

/// The hours to be ready for, and why; or what is missing to say so.
class ForecastPanel extends StatelessWidget {
  const ForecastPanel(this.forecast, {super.key});
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final f = forecast;
    final store = context.read<AppStore>();
    if (!f.ready) {
      final need = [
        if (f.missingCravings > 0)
          trn(f.missingCravings, '{n} more craving', '{n} more cravings'),
        if (f.missingDays > 0)
          trn(f.missingDays, '{n} more day', '{n} more days'),
      ].join(tr(' and '));
      final part =
          ((forecastMinCravings - f.missingCravings) / forecastMinCravings +
              (forecastMinDays - f.missingDays) / forecastMinDays) /
          2;
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(tr('No forecast yet'), style: Type.heading),
            Text(
              tr('An honest one needs {need} in the log.', {'need': need}),
              style: Type.body.copyWith(color: c.muted),
            ),
            Meter(value: part.clamp(0, 1).toDouble(), color: c.storm),
          ],
        ),
      );
    }
    if (f.windows.isEmpty) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(tr('No special hour'), style: Type.heading),
            Text(
              tr(
                'Your cravings are spread over the day. No time stands out enough to warn you about.',
              ),
              style: Type.body.copyWith(color: c.muted),
            ),
          ],
        ),
      );
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Be ready around'),
            style: Type.label.copyWith(color: c.muted),
          ),
          for (final (i, w) in f.windows.indexed) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: HairLine(),
              )
            else
              const SizedBox(height: 4),
            Text(windowText(w.hour), style: Type.title.copyWith(fontSize: 26)),
            Text(whyText(w), style: Type.body.copyWith(color: c.muted)),
            if (w.trigger != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextAction(
                  store.planFor(w.trigger) == null
                      ? tr('Plan for {trigger}', {'trigger': w.trigger!.inText})
                      : tr('See my plan for {trigger}', {
                          'trigger': w.trigger!.inText,
                        }),
                  onTap: () => unawaited(
                    context.push(
                      store.planFor(w.trigger) == null
                          ? '/plan/edit?trigger=${w.trigger!.id}'
                          : '/plan/edit?id=${store.planFor(w.trigger)!.id}',
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
