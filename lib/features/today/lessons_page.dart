import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../content/content.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../store/app_store.dart';
import 'next_action.dart';

/// Opens a health source in the browser. The app itself never goes online.
Future<void> openSource(BuildContext context, Source s) async {
  var ok = false;
  try {
    ok = await launchUrl(
      Uri.parse(s.url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // Shown below.
  }
  if (!ok && context.mounted) {
    showToast(
      context,
      tr('The browser did not open. The page is {url}', {'url': s.url}),
    );
  }
}

class SourceLink extends StatelessWidget {
  const SourceLink(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) {
    final s = sources[id]!;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Press(
        label: tr('Source: {name}. Opens the browser.', {'name': s.name}),
        onTap: () => unawaited(openSource(context, s)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  tr('Source: {name}', {'name': s.name}),
                  style: Type.small.copyWith(color: context.c.lightText),
                ),
              ),
              Icon(Ic.out, size: 16, color: context.c.lightText),
            ],
          ),
        ),
      ),
    );
  }
}

class LessonsPage extends StatelessWidget {
  const LessonsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final next = nextLesson(store);
    final main = Content.lessons.where((l) => !l.after).toList();
    final after = Content.lessons.where((l) => l.after).toList();
    Widget row(Lesson l) => NavRow(
      title: l.title,
      sub: l.id == next?.id ? tr('Next') : null,
      icon: l.id == next?.id ? Ic.book : null,
      done: store.lessonsRead.contains(l.id),
      onTap: () => unawaited(context.push('/lesson/${l.id}')),
    );
    return SubPage(
      title: tr('Lessons'),
      children: [
        Text(
          tr(
            'One a day for four weeks. Each takes a minute and ends with one small thing to do.',
          ),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        for (var w = 0; w * 7 < main.length; w++) ...[
          Heading(tr('Week {n}', {'n': w + 1})),
          Rows([for (final l in main.skip(w * 7).take(7)) row(l)]),
        ],
        Heading(tr('Later: surprises')),
        Rows([for (final l in after) row(l)]),
      ],
    );
  }
}

class LessonPage extends StatelessWidget {
  const LessonPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l = Content.lesson(id);
    if (l == null) return const LessonsPage();
    final c = context.c;
    final read = store.lessonsRead.contains(id);
    final done = store.actionsDone.contains(id);
    return SubPage(
      title: l.title,
      bottom: read
          ? LampButton(
              done ? tr('Done') : tr('I did it'),
              icon: done ? Ic.check : null,
              onTap: () async {
                if (!done) {
                  feelDone();
                  await store.doAction(id);
                }
                if (context.mounted) leave(context);
              },
            )
          : LampButton(
              tr('I’ve read it'),
              onTap: () {
                feelDone();
                unawaited(store.readLesson(id));
              },
            ),
      children: [
        for (final p in l.body.split('\n\n'))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              p,
              style: Type.body.copyWith(fontSize: 17, height: 1.55),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 4,
                height: 44,
                decoration: ShapeDecoration(
                  color: c.light,
                  shape: const StadiumBorder(),
                ),
              ),
              Expanded(child: Text(l.takeaway, style: Type.heading)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Icon(done ? Ic.check : Ic.target, color: c.sea, size: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      tr('Today’s small action'),
                      style: Type.label.copyWith(color: c.muted),
                    ),
                    Text(l.action, style: Type.strong),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (l.source != null) SourceLink(l.source!),
      ],
    );
  }
}
