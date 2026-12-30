import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/calc.dart';
import '../domain/labels.dart';
import '../domain/time.dart';
import '../domain/types.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';

/// Three quick questions, then a summary. Describe, never judge; nothing resets.
class SlipScreen extends StatefulWidget {
  const SlipScreen({super.key});

  @override
  State<SlipScreen> createState() => _SlipScreenState();
}

class _SlipScreenState extends State<SlipScreen> {
  int _step = 0; // 0 count, 1 trigger, 2 countermeasure, 3 summary
  int _cigarettes = 1;
  Trigger? _trigger;
  Countermeasure? _missing;
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final note = _note.text.trim();
      await context.read<AppStore>().logEvent(
        CravingEvent(
          type: EventType.slip,
          at: DateTime.now().millisecondsSinceEpoch,
          cigarettes: _cigarettes,
          trigger: _trigger,
          missing: _missing,
          source: EventSource.manual,
          note: note.isEmpty ? null : note,
        ),
      );
      if (mounted) setState(() => _step = 3);
    } catch (e) {
      if (mounted) await infoDialog(context, 'Could not save', '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _stepView(AppStore store) {
    switch (_step) {
      case 0:
        return Section(
          title: 'How many cigarettes?',
          description:
              'An honest number makes your stats useful. Nothing resets.',
          children: [
            StepperField(
              label: 'Cigarettes',
              value: _cigarettes,
              min: 1,
              max: 40,
              onChanged: (v) => setState(() => _cigarettes = v),
            ),
            PrimaryButton(
              title: 'Continue',
              onPressed: () => setState(() => _step = 1),
            ),
          ],
        );
      case 1:
        return Section(
          title: 'What was the main trigger?',
          description: 'Patterns are easier to beat once you can name them.',
          children: [
            ChoiceChips<Trigger>(
              options: Trigger.values,
              value: _trigger,
              onChanged: (t) => setState(() => _trigger = t),
              labelFor: triggerLabel,
            ),
            PrimaryButton(
              title: 'Continue',
              disabled: _trigger == null,
              onPressed: () => setState(() => _step = 2),
            ),
            Center(
              child: TextLink(
                'Skip',
                muted: true,
                onTap: () => setState(() => _step = 2),
              ),
            ),
          ],
        );
      case 2:
        return Section(
          title: 'What would have helped?',
          description: 'Which countermeasure was missing in that moment?',
          children: [
            ChoiceChips<Countermeasure>(
              options: Countermeasure.values,
              value: _missing,
              onChanged: (c) => setState(() => _missing = c),
              labelFor: countermeasureLabel,
            ),
            TextField(
              controller: _note,
              maxLength: 200,
              minLines: 3,
              maxLines: 5,
              style: const TextStyle(color: AppColors.text),
              decoration: const InputDecoration(
                hintText: 'Optional note for future you',
                counterText: '',
              ),
            ),
            PrimaryButton(
              title: _saving ? 'Saving…' : 'Save',
              disabled: _saving,
              onPressed: _save,
            ),
          ],
        );
      default:
        // The store already contains the slip, so the summary includes it.
        final progress = computeProgress(
          store.settings!,
          store.events,
          DateTime.now().millisecondsSinceEpoch,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            Semantics(
              header: true,
              child: const Text(
                "Logged. You're still on your way.",
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: FontSizes.title,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _SummaryCard(
              label: 'Smoke-free timer, still running',
              value: formatElapsed(progress.elapsedMs),
            ),
            _SummaryCard(
              label: 'Cravings resisted',
              value: '${progress.resisted} of ${progress.cravingsFaced}',
              footer:
                  '${formatPercent(progress.smokeFreePct)} smoke-free overall',
            ),
            _SummaryCard(
              label: 'Plan for next time',
              body: nextTimePlan(_missing),
            ),
            const Text(
              'If slips keep happening, a pharmacist or a local stop-smoking service can talk you through support options. Getting help is part of quitting, not a sign of failing.',
              style: mutedSmall,
            ),
            PrimaryButton(
              title: 'Back to Today',
              onPressed: () => context.go('/'),
            ),
            PrimaryButton(
              variant: ButtonVariant.secondary,
              title: 'Craving again? Start SOS',
              // Replace the debrief so Back from SOS returns to the tabs.
              onPressed: () => context.pushReplacement('/sos'),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    if (store.settings == null) return const Scaffold();
    return Scaffold(
      body: Screen(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Slip debrief',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_step < 3)
                IconButton(
                  tooltip: 'Close without saving',
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                ),
            ],
          ),
          if (_step < 3)
            const Text(
              'Slips are information, not failure. Three quick questions.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: FontSizes.body,
              ),
            ),
          _stepView(store),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, this.value, this.footer, this.body});
  final String label;
  final String? value;
  final String? footer;
  final String? body;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Spacing.lg),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(Radii.md),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.xs,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: FontSizes.small,
          ),
        ),
        if (value != null)
          Text(
            value!,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              fontFeatures: tabularFigures,
            ),
          ),
        if (footer != null)
          Text(
            footer!,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: FontSizes.small,
            ),
          ),
        if (body != null) Text(body!, style: bodyText),
      ],
    ),
  );
}
