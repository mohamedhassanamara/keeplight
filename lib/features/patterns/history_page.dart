import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';

/// Every entry, newest first, to read, complete or remove.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final events = store.events;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  IconTap(
                    Ic.back,
                    label: tr('Back'),
                    onTap: () => leave(context),
                  ),
                  const Spacer(),
                  const SosLamp(),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                itemCount: events.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            container: true,
                            header: true,
                            child: Text(
                              tr('Everything you logged'),
                              style: Type.title,
                            ),
                          ),
                          if (events.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                tr('Nothing so far.'),
                                style: Type.body.copyWith(
                                  color: context.c.muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }
                  final e = events[i - 1];
                  return Column(
                    children: [if (i > 1) const HairLine(), _Row(e, store.now)],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.e, this.now);
  final CravingEvent e;
  final int now;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final parts = [
      ?e.trigger?.label,
      ?e.place?.label,
      if (e.intensity != null) tr('strength {n} of 5', {'n': e.intensity!}),
    ];
    return NavRow(
      leading: Icon(
        e.isSlip ? Ic.note : Ic.lighthouse,
        size: 24,
        color: e.isSlip ? c.coral : c.lightText,
      ),
      title: e.isSlip
          ? trn(e.cigarettes, '{n} cigarette', '{n} cigarettes')
          : tr('Ridden out'),
      sub: [momentText(e.at, now), ...parts].join(' · '),
      onTap: () => unawaited(_open(context)),
    );
  }

  Future<void> _open(BuildContext context) => showPanel<void>(
    context,
    builder: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(momentText(e.at, now), style: Type.title),
        if (e.isSlip && e.missing != null)
          Text(
            tr('What was missing: {what}', {'what': e.missing!.label}),
            style: Type.body,
          ),
        if (e.note != null && e.note!.isNotEmpty)
          Text(e.note!, style: Type.body.copyWith(color: panel.c.muted)),
        if (e.isSlip && e.missing == null)
          SoftButton(
            tr('Take a minute for it'),
            onTap: () {
              Navigator.pop(panel);
              unawaited(context.push('/slip?id=${e.id}'));
            },
          ),
        TextAction(
          tr('Remove this entry'),
          color: panel.c.coral,
          onTap: () async {
            Navigator.pop(panel);
            final yes = await confirm(
              context,
              title: tr('Remove this entry?'),
              body: tr(
                'Your numbers are counted again without it. Nothing you earned is lost.',
              ),
              yes: tr('Remove'),
            );
            if (yes && context.mounted) {
              await context.read<AppStore>().removeEvent(e.id!);
            }
          },
        ),
      ],
    ),
  );
}
