import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../domain/format.dart';
import '../domain/quit_time.dart';
import '../domain/settings_draft.dart';
import '../domain/types.dart';
import '../services/notifications.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import 'common.dart';

class HabitFields extends StatefulWidget {
  const HabitFields({super.key, required this.draft, required this.onChanged});
  final SettingsDraft draft;
  final ValueChanged<SettingsDraft> onChanged;

  @override
  State<HabitFields> createState() => _HabitFieldsState();
}

class _HabitFieldsState extends State<HabitFields> {
  late final _price = TextEditingController(text: widget.draft.priceText);

  @override
  void didUpdateWidget(HabitFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_price.text != widget.draft.priceText) {
      _price.text = widget.draft.priceText;
    }
  }

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        StepperField(
          label: 'Cigarettes per day',
          value: d.cigsPerDay,
          min: 1,
          max: 80,
          onChanged: (v) => widget.onChanged(d.copyWith(cigsPerDay: v)),
        ),
        StepperField(
          label: 'Cigarettes per pack',
          value: d.cigsPerPack,
          min: 5,
          max: 50,
          onChanged: (v) => widget.onChanged(d.copyWith(cigsPerPack: v)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.xs,
          children: [
            const Text(
              'Pack price',
              style: TextStyle(color: AppColors.text, fontSize: FontSizes.body),
            ),
            TextField(
              controller: _price,
              onChanged: (text) =>
                  widget.onChanged(widget.draft.copyWith(priceText: text)),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              maxLength: 8,
              style: const TextStyle(color: AppColors.text, fontSize: 18),
              decoration: const InputDecoration(
                hintText: 'e.g. 9.50',
                counterText: '',
              ),
            ),
          ],
        ),
        const Text(
          'Currency',
          style: TextStyle(color: AppColors.text, fontSize: FontSizes.body),
        ),
        ChoiceChips<String>(
          options: currencies,
          value: d.currency,
          onChanged: (c) => widget.onChanged(d.copyWith(currency: c)),
        ),
      ],
    );
  }
}

class QuitTimeFields extends StatelessWidget {
  const QuitTimeFields({
    super.key,
    required this.quitAt,
    required this.onChanged,
  });
  final int quitAt;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final parts = splitQuitAt(quitAt, now);
    void update({int? daysAgo, int? hour, int? minute}) => onChanged(
      computeQuitAt(
        DateTime.now().millisecondsSinceEpoch,
        daysAgo ?? parts.daysAgo,
        hour ?? parts.hour,
        minute ?? parts.minute,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        PrimaryButton(
          variant: ButtonVariant.secondary,
          title: 'I quit right now',
          onPressed: () => onChanged(DateTime.now().millisecondsSinceEpoch),
        ),
        const Text(
          'or set an earlier time',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: FontSizes.small,
          ),
        ),
        StepperField(
          label: 'Days ago',
          value: parts.daysAgo,
          min: 0,
          max: 365,
          onChanged: (v) => update(daysAgo: v),
        ),
        StepperField(
          label: 'Hour',
          value: parts.hour,
          min: 0,
          max: 23,
          format: pad2,
          onChanged: (v) => update(hour: v),
        ),
        StepperField(
          label: 'Minute',
          value: parts.minute,
          min: 0,
          max: 55,
          step: 5,
          format: pad2,
          onChanged: (v) => update(minute: v),
        ),
        Text(
          'Quit time: ${formatDateTime(quitAt)}',
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: FontSizes.body,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Text("A quit time can't be in the future.", style: mutedSmall),
      ],
    );
  }
}

class DangerWindowsEditor extends StatelessWidget {
  const DangerWindowsEditor({
    super.key,
    required this.windows,
    required this.onChanged,
  });
  final List<DangerWindow> windows;
  final ValueChanged<List<DangerWindow>> onChanged;

  void _replace(DangerWindow next) =>
      onChanged([for (final w in windows) w.id == next.id ? next : w]);

  @override
  Widget build(BuildContext context) => Column(
    spacing: Spacing.sm,
    children: [
      for (final w in windows)
        Opacity(
          opacity: w.enabled ? 1 : 0.6,
          child: Container(
            padding: const EdgeInsets.all(Spacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: Row(
              spacing: Spacing.sm,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.label,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: FontSizes.body,
                        ),
                      ),
                      Text(
                        formatClock(w.hour, w.minute),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: FontSizes.small,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                _SmallButton(
                  label: '−15',
                  semantics: 'Earlier by 15 minutes',
                  onTap: () => _replace(shiftWindow(w, -15)),
                ),
                _SmallButton(
                  label: '+15',
                  semantics: 'Later by 15 minutes',
                  onTap: () => _replace(shiftWindow(w, 15)),
                ),
                Semantics(
                  label: '${w.label} danger window',
                  child: Switch(
                    value: w.enabled,
                    onChanged: (enabled) =>
                        _replace(w.copyWith(enabled: enabled)),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.semantics,
    required this.onTap,
  });
  final String label;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semantics,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.sm,
          vertical: Spacing.xs,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: FontSizes.small,
          ),
        ),
      ),
    ),
  );
}

class ReminderToggle extends StatelessWidget {
  const ReminderToggle({super.key});

  Future<void> _onToggle(BuildContext context, bool next) async {
    final store = context.read<AppStore>();
    if (!next) {
      await store.saveSettings((s) => s.copyWith(remindersEnabled: false));
      return;
    }
    final permission = await Notifications.requestPermission();
    if (permission.granted) {
      await store.saveSettings((s) => s.copyWith(remindersEnabled: true));
      return;
    }
    if (!context.mounted) return;
    if (permission.canAskAgain) {
      await infoDialog(
        context,
        'Notifications are off',
        'Intercept can only remind you if notifications are allowed.',
      );
    } else {
      final open = await confirmDialog(
        context,
        title: 'Notifications are off',
        message: 'Turn on notifications for Intercept in Settings.',
        confirmLabel: 'Open Settings',
      );
      if (open) await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<AppStore, bool>(
      (s) => s.settings?.remindersEnabled ?? false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        Row(
          spacing: Spacing.md,
          children: [
            const Expanded(
              child: Text(
                'Remind me 10 minutes before each enabled danger window',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: FontSizes.body,
                ),
              ),
            ),
            Semantics(
              label: 'Danger window reminders',
              child: Switch(
                value: enabled,
                onChanged: (v) => _onToggle(context, v),
              ),
            ),
          ],
        ),
        if (kDebugMode)
          PrimaryButton(
            variant: ButtonVariant.secondary,
            title: 'Send a test reminder in 5 s',
            onPressed: () async {
              final permission = await Notifications.requestPermission();
              if (permission.granted) await Notifications.sendTestReminder();
            },
          ),
      ],
    );
  }
}
