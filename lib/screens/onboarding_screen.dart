import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/settings_draft.dart';
import '../domain/types.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/settings_fields.dart';
import '../widgets/voice_note_recorder.dart';

const _stepCount = 5;

/// Five steps: welcome + disclaimer, habit, quit time, danger windows, voice note.
/// Saving with onboarded = true makes the router redirect to the tabs.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  bool _saving = false;
  SettingsDraft _draft = draftFromSettings(
    defaultSettings.copyWith(quitAt: DateTime.now().millisecondsSinceEpoch),
  );

  Future<void> _finish() async {
    final problem = validateDraft(_draft);
    if (problem != null) {
      await infoDialog(context, 'Check your answers', problem);
      setState(() => _step = 1);
      return;
    }
    setState(() => _saving = true);
    try {
      final draft = _draft;
      // Merges into any row the voice-note step already saved, keeping its path.
      await context.read<AppStore>().saveSettings(
        (s) => applyDraft(s, draft).copyWith(onboarded: true),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      await infoDialog(context, 'Could not save', '$e');
    }
  }

  Widget _stepView() {
    switch (_step) {
      case 0:
        return Section(
          title: 'Welcome to Intercept',
          children: [
            const Text(
              'Cravings usually rise, peak and pass within a few minutes. Intercept helps you ride each wave and tracks your progress without ever resetting you to Day 0.',
              style: bodyText,
            ),
            Container(
              padding: const EdgeInsets.all(Spacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(Radii.md),
              ),
              child: const Text(
                'Intercept is a self-help support tool, not medical treatment. It does not replace advice from a doctor, pharmacist or stop-smoking service. If you feel unwell or unsafe, contact a health professional.',
                style: mutedSmall,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                'Read the full disclaimer and sources',
                onTap: () => context.push('/about'),
              ),
            ),
          ],
        );
      case 1:
        final error = validateDraft(_draft);
        return Section(
          title: 'Your smoking habit',
          description: 'Used to calculate cigarettes avoided and money saved.',
          children: [
            HabitFields(
              draft: _draft,
              onChanged: (d) => setState(() => _draft = d),
            ),
            if (error != null)
              Text(
                error,
                style: const TextStyle(
                  color: AppColors.warning,
                  fontSize: FontSizes.small,
                ),
              ),
          ],
        );
      case 2:
        return Section(
          title: 'Your quit time',
          description: 'The timer starts here and never resets.',
          children: [
            QuitTimeFields(
              quitAt: _draft.quitAt,
              onChanged: (q) =>
                  setState(() => _draft = _draft.copyWith(quitAt: q)),
            ),
          ],
        );
      case 3:
        return Section(
          title: 'Danger windows',
          description: 'Times you usually smoke. Intercept can remind you 10 minutes before each enabled window.',
          children: [
            DangerWindowsEditor(
              windows: _draft.dangerWindows,
              onChanged: (w) =>
                  setState(() => _draft = _draft.copyWith(dangerWindows: w)),
            ),
          ],
        );
      default:
        return const Section(
          title: 'Your day-one voice note',
          description:
              'It plays during the last 45 seconds of every SOS session.',
          children: [
            VoiceNoteRecorder(),
            Text(
              'Optional. You can record or replace it later in Settings.',
              style: bodyText,
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canContinue = _step != 1 || validateDraft(_draft) == null;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AmbientBackground(
        child: Screen(
          children: [
            if (_step == 0)
              const Padding(
                padding: EdgeInsets.only(top: Spacing.lg),
                child: Center(child: BrandMark(size: 112)),
              ),
            ScreenTitle(
              title: _step == 0 ? 'Intercept' : 'Set up',
              subtitle: 'Step ${_step + 1} of $_stepCount',
            ),
            ExcludeSemantics(
              child: Row(
                spacing: Spacing.sm,
                children: [
                  for (var i = 0; i < _stepCount; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        height: i == _step ? 6 : 4,
                        decoration: BoxDecoration(
                          color: i <= _step
                              ? AppColors.primary
                              : AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0.08, 0),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              child: KeyedSubtree(key: ValueKey(_step), child: _stepView()),
            ),
            Row(
              spacing: Spacing.md,
              children: [
                if (_step > 0)
                  Expanded(
                    child: PrimaryButton(
                      variant: ButtonVariant.secondary,
                      title: 'Back',
                      onPressed: () => setState(() => _step--),
                    ),
                  ),
                Expanded(
                  child: _step < _stepCount - 1
                      ? PrimaryButton(
                          title: _step == 0 ? 'I understand' : 'Continue',
                          disabled: !canContinue,
                          onPressed: () => setState(() => _step++),
                        )
                      : PrimaryButton(
                          title: _saving ? 'Saving…' : 'Start',
                          disabled: _saving,
                          onPressed: _finish,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
