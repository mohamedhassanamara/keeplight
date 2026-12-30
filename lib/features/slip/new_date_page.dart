import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/time.dart';
import '../../store/app_store.dart';

/// Day chips and a time, for a moment in the coming two weeks or in the past.
class DatePick extends StatelessWidget {
  const DatePick({
    super.key,
    required this.at,
    required this.onPick,
    this.past = false,
  });
  final int at;
  final ValueChanged<int> onPick;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final picked = DateTime.fromMillisecondsSinceEpoch(at);
    int on(int day) => DateTime(
      now.year,
      now.month,
      now.day + day,
      picked.hour,
      picked.minute,
    ).millisecondsSinceEpoch;
    final offsets = past ? [0, -1, -2, -3] : [0, 1, 2, 3, 5, 7];
    final today = startOfLocalDay(now.millisecondsSinceEpoch);
    final chosen = offsets
        .where((d) => startOfLocalDay(on(d)) == startOfLocalDay(at))
        .firstOrNull;
    String name(int d) => switch (d) {
      0 => tr('Today'),
      1 => tr('Tomorrow'),
      -1 => tr('Yesterday'),
      _ => longDate(on(d)),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Choices(
          values: offsets,
          label: name,
          selected: chosen,
          onPick: (d) => onPick(on(d)),
        ),
        Rows([
          NavRow(
            icon: Ic.calendar,
            title: startOfLocalDay(at) == today ? tr('Today') : longDate(at),
            sub: tr('Another day'),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: picked,
                firstDate: past ? DateTime(1990) : now,
                lastDate: past ? now : now.add(const Duration(days: 90)),
              );
              if (d == null) return;
              onPick(
                DateTime(
                  d.year,
                  d.month,
                  d.day,
                  picked.hour,
                  picked.minute,
                ).millisecondsSinceEpoch,
              );
            },
          ),
          NavRow(
            icon: Ic.clock,
            title: timeText(at),
            sub: tr('Change the time'),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(picked),
              );
              if (t == null) return;
              onPick(
                DateTime(
                  picked.year,
                  picked.month,
                  picked.day,
                  t.hour,
                  t.minute,
                ).millisecondsSinceEpoch,
              );
            },
          ),
        ]),
      ],
    );
  }
}

/// A new start after smoking again. Nothing from before is lost.
class NewDatePage extends StatefulWidget {
  const NewDatePage({super.key});
  @override
  State<NewDatePage> createState() => _NewDatePageState();
}

class _NewDatePageState extends State<NewDatePage> {
  late int _at = () {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1, 8).millisecondsSinceEpoch;
  }();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return SubPage(
      title: tr('A new start'),
      bottom: LampButton(
        tr('Start then'),
        onTap: () async {
          await store.newQuit(_at < store.now ? store.now : _at);
          feelDone();
          if (context.mounted) leave(context);
        },
      ),
      children: [
        Text(
          tr(
            'Many people need more than one. You know much more now than you did the first time.',
          ),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 20),
        DatePick(at: _at, onPick: (v) => setState(() => _at = v)),
        const SizedBox(height: 20),
        Note(
          tr(
            'Your days, lanterns, places and plans all stay. The new time is added to them.',
          ),
          icon: Ic.lighthouse,
        ),
        const SizedBox(height: 12),
        Note(
          tr(
            'A doctor, pharmacist or stop-smoking service can make it easier this time, for example with nicotine replacement. Using it never counts as a slip.',
          ),
          icon: Ic.care,
        ),
      ],
    );
  }
}
