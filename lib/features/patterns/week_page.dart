import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/insights.dart';
import '../../domain/time.dart';
import '../../store/app_store.dart';
import '../plan/plan_page.dart' show PlanCard;

/// A few sentences about the week and one plan for the next.
class WeekPage extends StatefulWidget {
  const WeekPage({super.key});
  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  // Early in the week the finished one has more to tell.
  late int _back = () {
    final store = context.read<AppStore>();
    final early = DateTime.now().weekday <= 2;
    final started = store.standing.quitAt < startOfLocalWeek(store.now);
    return early && started ? 1 : 0;
  }();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final w = weekStory(store.events, store.now, store.forecast, back: _back);
    final c = context.c;
    final trigger = w.top ?? w.risk?.trigger;
    final plan = store.planFor(trigger);
    final lines = [
      if (w.all == 0)
        tr(
          'No craving was logged this week. Calm water, or a busy week; both are fine.',
        )
      else ...[
        if (w.ridden > 0)
          trn(
            w.ridden,
            'You rode out {n} craving. It is a lantern on the shore now.',
            'You rode out {n} cravings. Each one is a lantern on the shore now.',
          ),
        if (w.slips > 0)
          trn(
            w.slips,
            'You logged {n} slip, honestly. That is how the plan gets better.',
            'You logged {n} slips, honestly. That is how the plan gets better.',
          ),
      ],
      // Only a finished week can be compared.
      if (_back > 0 && w.before != null && w.all > 0 && w.before! > w.all)
        tr('That is fewer than the {n} of the week before.', {'n': w.before!})
      else if (_back > 0 && w.before != null && w.before! < w.all)
        tr(
          'That is more than the {n} of the week before. Some weeks have more weather.',
          {'n': w.before!},
        ),
      if (w.top != null)
        tr('Most of them had to do with {trigger}.', {
          'trigger': w.top!.inText,
        }),
      if (w.quietest != null)
        tr('{day} was quiet all day.', {
          'day': DateFormat.EEEE(L10n.code)
              .format(DateTime.fromMillisecondsSinceEpoch(w.quietest!)),
        }),
      if (w.risk != null && _back == 0) whyText(w.risk!),
    ];
    return SubPage(
      title: _back == 0 ? tr('This week') : tr('Last week'),
      children: [
        Text(
          tr('From {date}', {'date': dateText(w.start)}),
          style: Type.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: 16),
        Swap(
          child: Column(
            key: ValueKey(_back),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    l,
                    style: Type.heading.copyWith(
                      fontWeight: FontWeight.w400,
                      height: 1.45,
                    ),
                  ),
                ),
              Heading(tr('One plan for the next week')),
              if (plan != null) ...[
                PlanCard(plan),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Say it to yourself once, now. Or change it until it fits.',
                  ),
                  style: Type.small.copyWith(color: c.muted),
                ),
              ] else
                SoftButton(
                  trigger == null
                      ? tr('Write one')
                      : tr('Plan for {trigger}', {'trigger': trigger.inText}),
                  icon: Ic.plan,
                  onTap: () => unawaited(
                    context.push('/plan/edit?trigger=${trigger?.id ?? ''}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextAction(
          _back == 0 ? tr('Look at last week') : tr('Look at this week'),
          onTap: () => setState(() => _back = 1 - _back),
        ),
      ],
    );
  }
}
