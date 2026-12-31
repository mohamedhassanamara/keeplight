import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/share.dart';
import '../../domain/time.dart';
import '../../store/app_store.dart';

Future<void> showSharePanel(BuildContext context) =>
    showPanel<void>(context, builder: (_) => const ShareText());

/// The smoke-free percentage, and in plain words where it comes from.
class ShareText extends StatelessWidget {
  const ShareText({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.share;
    final muted = Type.body.copyWith(color: context.c.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          tr('{percent} smoke-free', {'percent': percent(s.shown)}),
          style: Type.title,
        ),
        Meter(value: s.shown / 100),
        const SizedBox(height: 2),
        Text(
          s.clean
              ? tr(
                  'By now it would have been about {of} cigarettes. You logged none.',
                  {'of': number(s.expected)},
                )
              : trn(
                  s.smoked,
                  '{n} cigarette, where it would have been about {of} by now.',
                  '{n} cigarettes, where it would have been about {of} by now.',
                  {'of': number(s.expected)},
                ),
          style: Type.body,
        ),
        if (s.pullEnds case final ends?)
          Note(pullText(ends, store.now), icon: Ic.cloud)
        else if (s.thisWeek >= Share.freePerWeek)
          Note(closeText(), icon: Ic.info),
        Text(
          tr(
            'One or two in a week count as they are. More than that close together weigh more, because that is when smoking comes back. The extra weight fades over four weeks.',
          ),
          style: muted,
        ),
      ],
    );
  }
}

/// Cigarettes came close together: said once, with the way out.
String pullText(int ends, int now) {
  final days = ((ends - now) / dayMs).ceil();
  return trn(
    days,
    'A few came close together, so they weigh more for now. Without another one, that is gone in {n} day.',
    'A few came close together, so they weigh more for now. Without another one, that is gone in {n} days.',
  );
}

String closeText() => tr(
  'Another one this week would weigh more. This is a good moment to use SOS early.',
);
