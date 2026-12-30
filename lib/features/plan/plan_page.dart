import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/standing.dart';
import '../../domain/types.dart';
import '../../services/media.dart';
import '../../services/native.dart';
import '../../store/app_store.dart';
import 'recorder.dart';

/// Everything prepared on a clear day.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final contact = store.contact;
    return SubPage(
      title: tr('My plan'),
      children: [
        for (final p in store.plans)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PlanCard(p),
          ),
        SoftButton(
          store.plans.isEmpty
              ? tr('Write the first plan')
              : tr('Add another plan'),
          icon: Ic.plus,
          onTap: () => unawaited(context.push('/plan/edit')),
        ),
        const SizedBox(height: 24),
        Rows([
          NavRow(
            icon: Ic.reasons,
            title: tr('My reasons'),
            sub: store.reasons.isEmpty
                ? tr('None yet')
                : trn(store.reasons.length, '{n} reason', '{n} reasons'),
            onTap: () => unawaited(context.push('/plan/reasons')),
          ),
          NavRow(
            icon: Ic.voice,
            title: tr('Note to myself'),
            sub: store.settings.voiceNotePath == null
                ? tr('Not recorded yet')
                : tr('Ready when you need it'),
            onTap: () => unawaited(context.push('/plan/voice')),
          ),
          NavRow(
            icon: Ic.call,
            title: contact == null
                ? tr('Someone to call')
                : contact.name.isEmpty
                ? contact.phone
                : contact.name,
            sub: contact == null
                ? tr('Nobody chosen')
                : tr('Your person in SOS'),
            onTap: () => unawaited(_contact(context, store)),
          ),
          NavRow(
            icon: Ic.book,
            title: tr('Lessons'),
            sub: tr('{n} of {of} read', {
              'n': store.lessonsRead.length,
              'of': Content.lessons.length,
            }),
            onTap: () => unawaited(context.push('/lessons')),
          ),
          NavRow(
            icon: Ic.calendar,
            title: store.phase == Phase.before
                ? tr('My start date')
                : tr('My start'),
            sub: longDate(store.standing.quitAt),
            onTap: () => unawaited(context.push('/settings')),
          ),
        ]),
      ],
    );
  }

  Future<void> _contact(BuildContext context, AppStore store) async {
    if (store.contact == null) {
      final p = await Native.pickContact();
      if (p != null) await store.setContact(p);
      return;
    }
    await showPanel<void>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(store.contact!.name, style: Type.title),
          Text(
            store.contact!.phone,
            style: Type.body.copyWith(color: context.c.muted),
          ),
          SoftButton(
            tr('Choose someone else'),
            onTap: () async {
              Navigator.pop(context);
              final p = await Native.pickContact();
              if (p != null) await store.setContact(p);
            },
          ),
          TextAction(
            tr('Remove'),
            color: context.c.coral,
            onTap: () {
              unawaited(store.setContact(null));
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

/// "If …, I will …"
class PlanCard extends StatelessWidget {
  const PlanCard(this.plan, {super.key});
  final IfThenPlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      onTap: () => unawaited(context.push('/plan/edit?id=${plan.id}')),
      label: '${plan.ifText}, ${tr('I will')} ${plan.thenText}. ${tr('Edit')}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Icon(plan.trigger.icon, size: 26, color: c.storm),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${plan.ifText}, ',
                    style: TextStyle(color: c.muted),
                  ),
                  TextSpan(
                    text: '${tr('I will')} ${plan.thenText}.',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              style: Type.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// The day-one note: the clear-headed you, for the hard minute.
class VoiceNotePage extends StatefulWidget {
  const VoiceNotePage({super.key});
  @override
  State<VoiceNotePage> createState() => _VoiceNotePageState();
}

class _VoiceNotePageState extends State<VoiceNotePage> {
  bool _again = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final path = store.settings.voiceNotePath;
    final have = Media.exists(path);
    return SubPage(
      title: tr('Note to myself'),
      children: [
        Text(
          have && !_again
              ? tr(
                  'You can play it in SOS with one tap. It never starts by itself.',
                )
              : tr(
                  'Talk to the you who is about to give in. Say why you started, and what they should do for the next three minutes.',
                ),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 28),
        if (have && !_again) ...[
          AudioLine(
            key: ValueKey(path),
            path: Media.resolve(path!).path,
            large: true,
          ),
          const SizedBox(height: 28),
          SoftButton(
            tr('Record a new one'),
            icon: Ic.voice,
            onTap: () => setState(() => _again = true),
          ),
          TextAction(
            tr('Delete it'),
            color: context.c.coral,
            onTap: () async {
              final yes = await confirm(
                context,
                title: tr('Delete your note?'),
                body: tr(
                  'The recording is removed from this phone and can’t be brought back.',
                ),
                yes: tr('Delete it'),
              );
              if (yes) await store.setVoiceNote(null);
            },
          ),
        ] else ...[
          Recorder(
            folder: 'voice',
            onKeep: (p) async {
              await store.setVoiceNote(p);
              if (mounted) setState(() => _again = false);
            },
          ),
          const SizedBox(height: 24),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(tr('If you don’t know how to start'), style: Type.strong),
                Text(
                  tr(
                    '“Hey, it’s me. I know it’s loud right now. I stopped because… Put your hands around something cold. It goes down. I’ll wait with you.”',
                  ),
                  style: Type.body.copyWith(color: context.c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Note(tr('It stays on this phone.'), icon: Ic.lock),
        ],
      ],
    );
  }
}
