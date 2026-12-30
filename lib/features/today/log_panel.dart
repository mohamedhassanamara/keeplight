import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';
import '../sos/sos_screen.dart' show StrengthPicker;

/// For what is already over: a craving that went by, or a cigarette.
Future<void> showLogPanel(BuildContext context) =>
    showPanel<void>(context, builder: (_) => const _Log());

class _Log extends StatefulWidget {
  const _Log();
  @override
  State<_Log> createState() => _LogState();
}

class _LogState extends State<_Log> {
  CravingEvent? _event;
  bool _busy = false;

  Future<void> _rode() async {
    if (_busy) return;
    _busy = true;
    final store = context.read<AppStore>();
    final e = await store.logEvent(
      CravingEvent(
        type: EventType.resisted,
        at: store.now,
        cigarettes: 0,
        source: EventSource.manual,
      ),
    );
    Feel.settle();
    Feel.play(Sfx.lantern);
    if (mounted) setState(() => _event = e);
  }

  Future<void> _save(CravingEvent e) async {
    setState(() => _event = e);
    await context.read<AppStore>().updateEvent(
      e,
      reflected: e.trigger != null && e.intensity != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = _event;
    return Swap(
      child: e == null
          ? Column(
              key: const ValueKey(0),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(tr('What happened?'), style: Type.title),
                const SizedBox(height: 4),
                SoftButton(
                  tr('A craving came and went'),
                  icon: Ic.check,
                  onTap: () => unawaited(_rode()),
                ),
                SoftButton(
                  tr('I smoked'),
                  icon: Ic.note,
                  onTap: () {
                    final router = GoRouter.of(context);
                    Navigator.pop(context);
                    unawaited(router.push('/slip'));
                  },
                ),
                TextAction(
                  tr('See everything so far'),
                  onTap: () {
                    final router = GoRouter.of(context);
                    Navigator.pop(context);
                    unawaited(router.push('/history'));
                  },
                ),
              ],
            )
          : Column(
              key: const ValueKey(1),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Text(tr('One more lantern on the shore.'), style: Type.title),
                Text(tr('If you like: what set it off?'), style: Type.strong),
                Choices(
                  values: Trigger.values,
                  label: (t) => t.label,
                  icon: (t) => t.icon,
                  selected: e.trigger,
                  onPick: (t) => unawaited(_save(e.copyWith(trigger: t))),
                ),
                Text(tr('Where were you?'), style: Type.strong),
                Choices(
                  values: Place.values,
                  label: (t) => t.label,
                  icon: (t) => t.icon,
                  selected: e.place,
                  onPick: (t) => unawaited(_save(e.copyWith(place: t))),
                ),
                Text(tr('How strong was it?'), style: Type.strong),
                StrengthPicker(
                  value: e.intensity,
                  onPick: (i) => unawaited(_save(e.copyWith(intensity: i))),
                ),
                LampButton(tr('Done'), onTap: () => Navigator.pop(context)),
                TextAction(
                  tr('Undo, that was a mistake'),
                  onTap: () {
                    unawaited(context.read<AppStore>().removeEvent(e.id!));
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
    );
  }
}
