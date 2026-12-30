import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../content/content.dart';
import '../../content/help.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../store/app_store.dart';
import '../today/lessons_page.dart' show openSource;

Future<void> dial(BuildContext context, String number) async {
  var ok = false;
  try {
    ok = await launchUrl(
      Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^0-9+*#]'), '')),
    );
  } catch (_) {
    // Shown below.
  }
  if (ok || !context.mounted) return;
  await Clipboard.setData(ClipboardData(text: number));
  if (context.mounted) {
    showToast(
      context,
      tr('This device can’t call. {number} is copied.', {'number': number}),
    );
  }
}

/// For a heavy moment: people, not an exercise.
class CarePage extends StatelessWidget {
  const CarePage({super.key});

  @override
  Widget build(BuildContext context) {
    final contact = context.watch<AppStore>().contact;
    final region =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    final lines = helpFor(region);
    return SubPage(
      title: tr('You don’t have to carry this alone'),
      children: [
        Text(
          tr(
            'Feeling low can happen when you stop smoking, and it can also have other reasons. Either way, it is worth telling someone today: a person you trust, or a doctor.',
          ),
          style: Type.body,
        ),
        const SizedBox(height: 20),
        if (contact != null) ...[
          LampButton(
            tr('Call {name}', {
              'name': contact.name.isEmpty ? contact.phone : contact.name,
            }),
            icon: Ic.call,
            onTap: () => unawaited(dial(context, contact.phone)),
          ),
          const SizedBox(height: 20),
        ],
        Text(
          tr('If you might hurt yourself, or you are in danger, call now:'),
          style: Type.strong,
        ),
        const SizedBox(height: 6),
        if (lines.isEmpty)
          Text(
            tr('The emergency number of the country you are in.'),
            style: Type.body,
          )
        else
          Rows([
            for (final l in lines)
              NavRow(
                icon: Ic.call,
                title: l.number,
                sub: l.name,
                onTap: () => unawaited(dial(context, l.number)),
              ),
          ]),
        const SizedBox(height: 14),
        SoftButton(
          tr('Find a helpline in my country'),
          icon: Ic.out,
          onTap: () => unawaited(
            openSource(context, const Source('Find A Helpline', helpDirectory)),
          ),
        ),
        const SizedBox(height: 24),
        Note(
          tr(
            'If you take medicine for your mental health, talk to your doctor about stopping smoking. It can change how some medicines work.',
          ),
          icon: Ic.care,
        ),
      ],
    );
  }
}
