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
import '../../domain/milestones.dart';
import '../../store/app_store.dart';
import '../today/lessons_page.dart' show SourceLink;
import 'photos.dart';
import 'places.dart';

class MilestonePage extends StatelessWidget {
  const MilestonePage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final m = Milestone.fromId(id) ?? Milestone.m20;
    final text = Content.milestones[m]!;
    final c = context.c;
    final at = store.milestoneAt(m);
    final s = store.standing;
    final slipped = s.lastSlipAt != null;
    final photo = store.selfies[m.name];
    return SubPage(
      children: [
        Center(
          child: Hero(
            tag: 'place-${m.name}',
            child: PlaceArt(m, size: 250, lit: at == null ? .12 : 1),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${text.when} · ${text.place}',
          style: Type.label.copyWith(color: c.lightText),
        ),
        const SizedBox(height: 4),
        Semantics(
          container: true,
          header: true,
          child: Text(text.title, style: Type.title),
        ),
        const SizedBox(height: 12),
        Text(text.body, style: Type.body.copyWith(fontSize: 18)),
        SourceLink(text.source),
        Note(
          tr(
            'This is what happens on average in large groups of people. Your body has its own pace.',
          ),
        ),
        const SizedBox(height: 24),
        if (at != null)
          Panel(
            child: Row(
              spacing: 12,
              children: [
                Icon(Ic.check, color: c.sea),
                Expanded(
                  child: Text(
                    tr('You reached this place on {date}.', {
                      'date': dateText(at),
                    }),
                    style: Type.strong,
                  ),
                ),
              ],
            ),
          )
        else if (s.started) ...[
          Meter(value: NextMilestone(m, s.runMs).fraction),
          const SizedBox(height: 8),
          Text(
            tr('{time} to go', {
              'time': spanText(NextMilestone(m, s.runMs).remainingMs),
            }),
            style: Type.strong,
          ),
          if (slipped)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  'This one counts from your last cigarette, because your body does. Everything you reached stays yours.',
                ),
                style: Type.small.copyWith(color: c.muted),
              ),
            ),
        ],
        if (at != null) ...[
          const SizedBox(height: 12),
          if (photo == null)
            SoftButton(
              tr('Add a photo of today'),
              icon: Ic.camera,
              onTap: () => unawaited(addSelfie(context, m)),
            )
          else
            Rows([
              NavRow(
                icon: Ic.image,
                title: tr('Your photo'),
                sub: dateText(photo.takenAt),
                onTap: () => unawaited(context.push('/photo/${m.name}')),
              ),
            ]),
        ],
      ],
    );
  }
}
