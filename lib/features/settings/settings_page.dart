import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/standing.dart';
import '../../store/app_store.dart';
import '../journey/photos.dart' show unlockPhotos;
import '../slip/new_date_page.dart' show DatePick;
import 'number_fields.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    void go(String route) => unawaited(context.push(route));
    Widget flag(String key, String title, IconData icon, {String? sub}) =>
        SwitchRow(
          title: title,
          sub: sub,
          icon: icon,
          value: store.flag(key),
          onChanged: (v) => unawaited(store.setFlag(key, on: v)),
        );
    return SubPage(
      title: tr('Settings'),
      children: [
        Rows([
          NavRow(
            icon: Ic.calendar,
            title: store.phase == Phase.before
                ? tr('My start date')
                : tr('When I stopped'),
            sub:
                '${longDate(store.standing.quitAt)}, ${timeText(store.standing.quitAt)}',
            onTap: () => unawaited(_date(context, store)),
          ),
          NavRow(
            icon: Ic.bell,
            title: tr('Reminders'),
            sub: store.settings.remindersEnabled ? tr('On') : tr('Off'),
            onTap: () => go('/settings/reminders'),
          ),
        ]),
        Heading(tr('Before I stopped')),
        NumberFields(
          value: store.settings,
          onChanged: (s) => unawaited(
            store.saveSettings(
              (now) => now.copyWith(
                cigsPerDay: s.cigsPerDay,
                cigsPerPack: s.cigsPerPack,
                packPrice: s.packPrice,
                currency: s.currency,
              ),
            ),
          ),
        ),
        Heading(tr('Look and feel')),
        Choices(
          values: const ['system', 'dark', 'light'],
          label: (v) => switch (v) {
            'dark' => tr('Night'),
            'light' => tr('Day'),
            _ => tr('Like my phone'),
          },
          selected: store.pref('theme') ?? 'system',
          onPick: (v) =>
              unawaited(store.setPref('theme', v == 'system' ? null : v)),
        ),
        const SizedBox(height: 8),
        Rows([
          flag('haptics', tr('Vibration'), Ic.haptics),
          flag(
            'sounds',
            tr('Sounds'),
            Ic.sound,
            sub: tr('Never when your phone is on silent'),
          ),
          flag('voice', tr('Guiding voice in SOS'), Ic.voice),
          flag('gale', tr('Gale, the seabird'), Ic.bird),
        ]),
        Heading(tr('My data')),
        Rows([
          SwitchRow(
            icon: Ic.lock,
            title: tr('Lock my photos'),
            sub: tr('Opens with the same unlock as this phone'),
            value: store.flag('lockPhotos', or: false),
            onChanged: (v) async {
              // Turning it on or off needs the lock itself to work.
              if (await unlockPhotos()) {
                await store.setFlag('lockPhotos', on: v);
              } else if (context.mounted) {
                showToast(
                  context,
                  tr('This phone could not confirm that it is you.'),
                );
              }
            },
          ),
          NavRow(
            icon: Ic.save,
            title: tr('Backup and restore'),
            onTap: () => go('/settings/backup'),
          ),
        ]),
        Heading(tr('Help')),
        Rows([
          NavRow(
            icon: Ic.care,
            title: tr('I need more than an app'),
            onTap: () => go('/care'),
          ),
          NavRow(
            icon: Ic.lighthouse,
            title: tr('Try SOS while it is calm'),
            onTap: () => go('/sos?practice=1'),
          ),
          NavRow(
            icon: Ic.info,
            title: tr('About, health and privacy'),
            onTap: () => go('/settings/about'),
          ),
        ]),
      ],
    );
  }

  Future<void> _date(BuildContext context, AppStore store) =>
      showPanel<void>(context, builder: (_) => _MoveDate(store));
}

class _MoveDate extends StatefulWidget {
  const _MoveDate(this.store);
  final AppStore store;
  @override
  State<_MoveDate> createState() => _MoveDateState();
}

class _MoveDateState extends State<_MoveDate> {
  late int _at = widget.store.standing.quitAt;
  late final bool _past = widget.store.standing.started;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      Text(
        _past ? tr('When did you stop?') : tr('When do you start?'),
        style: Type.title,
      ),
      DatePick(at: _at, past: _past, onPick: (v) => setState(() => _at = v)),
      LampButton(
        tr('Save'),
        onTap: () {
          final now = widget.store.now;
          unawaited(widget.store.moveQuit(_past && _at > now ? now : _at));
          Navigator.pop(context);
        },
      ),
      if (_past)
        TextAction(
          tr('I want to start again from a new date'),
          onTap: () {
            final router = GoRouter.of(context);
            Navigator.pop(context);
            unawaited(router.push('/newdate'));
          },
        ),
    ],
  );
}
