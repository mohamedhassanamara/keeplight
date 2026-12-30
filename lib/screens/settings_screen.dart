import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/settings_draft.dart';
import '../domain/types.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import '../widgets/settings_fields.dart';
import '../widgets/voice_note_recorder.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.select<AppStore, Settings?>((s) => s.settings);
    // Only null for a split second after "Delete all data".
    if (settings == null) return const SizedBox.shrink();
    return _SettingsForm(settings: settings);
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm({required this.settings});
  final Settings settings;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late SettingsDraft _draft = draftFromSettings(widget.settings);
  bool _saving = false;

  @override
  void didUpdateWidget(_SettingsForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Settings saved elsewhere (voice note, reminders) must not discard an edit in progress,
    // but if nothing was edited, follow the store.
    if (_draft == draftFromSettings(oldWidget.settings)) {
      _draft = draftFromSettings(widget.settings);
    }
  }

  Future<void> _persist() async {
    setState(() => _saving = true);
    try {
      final draft = _draft;
      final store = context.read<AppStore>();
      await store.saveSettings((s) => applyDraft(s, draft));
      // Normalize (e.g. "9,50" → "9.5") so the form is clean again.
      if (mounted && store.settings != null) {
        setState(() => _draft = draftFromSettings(store.settings!));
      }
    } catch (e) {
      if (mounted) await infoDialog(context, 'Could not save', '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onSave() async {
    final error = validateDraft(_draft);
    if (error != null) {
      await infoDialog(context, 'Check your settings', error);
      return;
    }
    if (_draft.quitAt != widget.settings.quitAt) {
      final ok = await confirmDialog(
        context,
        title: 'Change your quit time?',
        message: 'This is for correcting a mistake. Slips never require it: they are logged separately and never reset your timer.',
        confirmLabel: 'Change it',
      );
      if (!ok) return;
    }
    await _persist();
  }

  Future<void> _onDeleteAll() async {
    final store = context.read<AppStore>();
    final ok = await confirmDialog(
      context,
      title: 'Delete all data?',
      message: 'This removes your settings, logs, selfies and wishlist from this phone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok) await store.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final error = validateDraft(_draft);
    final dirty = _draft != draftFromSettings(widget.settings);

    return Screen(
      children: [
        const ScreenTitle(title: 'Settings'),
        Section(
          title: 'Smoking habit',
          children: [
            HabitFields(
              draft: _draft,
              onChanged: (d) => setState(() => _draft = d),
            ),
          ],
        ),
        Section(
          title: 'Quit time',
          children: [
            QuitTimeFields(
              quitAt: _draft.quitAt,
              onChanged: (q) =>
                  setState(() => _draft = _draft.copyWith(quitAt: q)),
            ),
          ],
        ),
        Section(
          title: 'Danger windows',
          description: 'Reminders 10 minutes before each enabled window.',
          children: [
            DangerWindowsEditor(
              windows: _draft.dangerWindows,
              onChanged: (w) =>
                  setState(() => _draft = _draft.copyWith(dangerWindows: w)),
            ),
          ],
        ),
        const Section(
          title: 'Reminders',
          description: 'Local notifications only. Nothing leaves your phone.',
          children: [ReminderToggle()],
        ),
        const Section(
          title: 'Day-one voice note',
          description: 'Plays during the last 45 seconds of every SOS session.',
          children: [VoiceNoteRecorder()],
        ),
        if (error != null)
          Text(
            error,
            style: const TextStyle(
              color: AppColors.warning,
              fontSize: FontSizes.small,
            ),
          ),
        PrimaryButton(
          title: _saving ? 'Saving…' : 'Save changes',
          disabled: !dirty || _saving,
          onPressed: _onSave,
        ),
        Section(
          title: 'About',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                'Disclaimer and sources',
                onTap: () => context.push('/about'),
              ),
            ),
          ],
        ),
        PrimaryButton(
          variant: ButtonVariant.danger,
          title: 'Delete all data',
          onPressed: _onDeleteAll,
        ),
      ],
    );
  }
}
