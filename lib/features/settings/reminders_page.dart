import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../services/notifications.dart';
import '../../store/app_store.dart';

/// Turns reminders on, asking the phone first. False if it said no.
Future<bool> turnOnReminders(BuildContext context, AppStore store) async {
  final p = await Notifications.requestPermission();
  if (p.granted) {
    await store.saveSettings((s) => s.copyWith(remindersEnabled: true));
    return true;
  }
  if (context.mounted) {
    showToast(
      context,
      tr('Notifications are off for Intercept in your phone’s settings.'),
      action: p.canAskAgain ? null : tr('Open'),
      onAction: () => unawaited(openAppSettings()),
    );
  }
  return false;
}

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final r = store.reminders;
    final on = r.enabled;
    final notices = on ? store.notices() : const <Notice>[];
    Widget kind(String key, String title, String sub) => SwitchRow(
      title: title,
      sub: sub,
      value: store.flag('r.$key'),
      onChanged: (v) => unawaited(store.setFlag('r.$key', on: v)),
    );
    Widget hour(String key, String title, int value) => NavRow(
      title: title,
      trailing: Text(hourText(value), style: Type.strong),
      onTap: () => unawaited(_hour(context, store, key, title, value)),
    );
    return SubPage(
      title: tr('Reminders'),
      children: [
        Text(
          tr('Few, and quiet at night. Never to pull you back into the app.'),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 12),
        Rows([
          SwitchRow(
            title: tr('Reminders'),
            icon: Ic.bell,
            value: on,
            onChanged: (v) => unawaited(
              v
                  ? turnOnReminders(context, store)
                  : store.saveSettings(
                      (s) => s.copyWith(remindersEnabled: false),
                    ),
            ),
          ),
        ]),
        if (on) ...[
          if (notices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      tr('Next, {when}', {
                        'when': momentText(
                          notices.first.at.millisecondsSinceEpoch,
                          store.now,
                        ),
                      }),
                      style: Type.label.copyWith(color: context.c.muted),
                    ),
                    Text(notices.first.title, style: Type.strong),
                    Text(notices.first.body, style: Type.small),
                  ],
                ),
              ),
            ),
          Heading(tr('What about')),
          Rows([
            kind(
              'risk',
              tr('Before a hard hour'),
              tr('Shortly before the times you usually get cravings'),
            ),
            kind('checkIn', tr('How are you?'), tr('One small question')),
            kind('lesson', tr('Today’s lesson'), tr('In the first four weeks')),
            kind(
              'milestones',
              tr('A place reached'),
              tr('When the light gets further'),
            ),
          ]),
          Heading(tr('How many a day, at most')),
          Choices(
            values: const [1, 2, 3, 4, 5],
            label: (n) => '$n',
            selected: r.perDay,
            onPick: (n) => unawaited(store.setPref('r.perDay', '$n')),
          ),
          const SizedBox(height: 12),
          Text(
            tr('In the first three days'),
            style: Type.body.copyWith(color: context.c.muted),
          ),
          const SizedBox(height: 8),
          Choices(
            values: const [1, 2, 3, 4, 5],
            label: (n) => '$n',
            selected: r.perDayFirst72,
            onPick: (n) => unawaited(store.setPref('r.first', '$n')),
          ),
          Heading(tr('Quiet hours')),
          Rows([
            hour('quietFrom', tr('From'), r.quietFrom),
            hour('quietTo', tr('Until'), r.quietTo),
          ]),
          Heading(tr('My own hard times')),
          Text(
            store.forecast.ready
                ? tr('The forecast uses your log now. These are added to it.')
                : tr('Used until there is enough in your log for a forecast.'),
            style: Type.body.copyWith(color: context.c.muted),
          ),
          Rows([
            for (final w in store.settings.dangerWindows)
              SwitchRow(
                title: w.text,
                sub: timeText(
                  DateTime(2026, 1, 1, w.hour, w.minute).millisecondsSinceEpoch,
                ),
                value: w.enabled,
                onChanged: (v) =>
                    unawaited(_window(store, w.copyWith(enabled: v))),
              ),
          ]),
          TextAction(
            tr('Change the times'),
            onTap: () => unawaited(_times(context, store)),
          ),
          Heading(tr('On the lock screen')),
          Rows([
            SwitchRow(
              title: tr('Say what it is about'),
              sub: tr('Off: no reminder mentions smoking or cravings'),
              icon: Ic.lock,
              value: store.flag('plainWords', or: false),
              onChanged: (v) => unawaited(store.setFlag('plainWords', on: v)),
            ),
          ]),
        ],
      ],
    );
  }

  Future<void> _window(AppStore store, DangerWindow w) => store.saveSettings(
    (s) => s.copyWith(
      dangerWindows: [for (final o in s.dangerWindows) o.id == w.id ? w : o],
    ),
  );

  Future<void> _times(BuildContext context, AppStore store) => showPanel<void>(
    context,
    builder: (_) => ListenableBuilder(
      listenable: store,
      builder: (context, _) => Rows([
        for (final w in store.settings.dangerWindows)
          NavRow(
            title: w.text,
            trailing: Text(
              timeText(
                DateTime(2026, 1, 1, w.hour, w.minute).millisecondsSinceEpoch,
              ),
              style: Type.strong,
            ),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: w.hour, minute: w.minute),
              );
              if (t != null) {
                await _window(
                  store,
                  w.copyWith(hour: t.hour, minute: t.minute),
                );
              }
            },
          ),
      ]),
    ),
  );

  Future<void> _hour(
    BuildContext context,
    AppStore store,
    String key,
    String title,
    int value,
  ) => showPanel<void>(
    context,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(title, style: Type.title),
        Choices(
          values: [for (var h = 0; h < 24; h++) h],
          label: hourText,
          selected: value,
          onPick: (h) {
            unawaited(store.setPref('r.$key', '$h'));
            Navigator.pop(context);
          },
        ),
      ],
    ),
  );
}
