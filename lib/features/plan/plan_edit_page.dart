import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';

/// One moment, one move.
class PlanEditPage extends StatefulWidget {
  const PlanEditPage({super.key, this.id, this.trigger});
  final int? id;
  final String? trigger;
  @override
  State<PlanEditPage> createState() => _PlanEditPageState();
}

class _PlanEditPageState extends State<PlanEditPage> {
  final _if = TextEditingController(), _then = TextEditingController();
  Trigger? _trigger;
  IfThenPlan? _old;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _old = store.plans.where((p) => p.id == widget.id).firstOrNull;
    _pick(
      _old?.trigger ??
          Trigger.fromId(widget.trigger) ??
          (store.planFor(store.topTrigger) == null ? store.topTrigger : null),
    );
    if (_old case final p?) {
      _if.text = p.ifText;
      _then.text = p.thenText;
    }
    _then.addListener(() => setState(() {}));
  }

  void _pick(Trigger? t) {
    if (t == null) return;
    // Own words are never replaced, only an untouched suggestion.
    if (_if.text.isEmpty || _if.text == _trigger?.ifText) _if.text = t.ifText;
    _trigger = t;
  }

  @override
  void dispose() {
    _if.dispose();
    _then.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final t = _trigger;
    return SubPage(
      title: tr('If this happens, I will…'),
      bottom: LampButton(
        tr('Save'),
        onTap: t == null || _then.text.trim().isEmpty || _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await store.savePlan(
                  IfThenPlan(
                    id: _old?.id,
                    trigger: t,
                    ifText: _if.text.trim().isEmpty
                        ? t.ifText
                        : _if.text.trim(),
                    thenText: _then.text.trim(),
                    updatedAt: store.now,
                  ),
                );
                feelDone();
                if (context.mounted) leave(context);
              },
      ),
      children: [
        Choices(
          values: Trigger.values,
          label: (t) => t.label,
          icon: (t) => t.icon,
          selected: t,
          onPick: (v) => setState(() => _pick(v)),
        ),
        if (t != null) ...[
          const SizedBox(height: 24),
          Semantics(
            container: true,
            child: TextField(
              controller: _if,
              style: Type.strong,
              minLines: 1,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(tr('I will'), style: Type.heading),
          ),
          Semantics(
            container: true,
            child: TextField(
              controller: _then,
              style: Type.strong,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: tr('something small, in the next ten seconds'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Choices(
            values: t.thenTexts,
            label: (s) => s,
            selected: _then.text,
            onPick: (s) => _then.text = s,
          ),
        ],
        if (_old != null) ...[
          const SizedBox(height: 20),
          TextAction(
            tr('Delete this plan'),
            color: context.c.coral,
            onTap: () async {
              final yes = await confirm(
                context,
                title: tr('Delete this plan?'),
                body: tr('You can always write a new one.'),
                yes: tr('Delete it'),
              );
              if (!yes) return;
              await store.removePlan(_old!.id!);
              if (context.mounted) leave(context);
            },
          ),
        ],
      ],
    );
  }
}
