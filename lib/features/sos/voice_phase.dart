import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/media.dart';
import '../../store/app_store.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/voice_note_recorder.dart';

/// The listening phase: plays the day-one voice note automatically (even on
/// silent), and falls back to the written affirmation when there is none.
class VoicePhase extends StatefulWidget {
  const VoicePhase({super.key, required this.affirmation});
  final String affirmation;

  @override
  State<VoicePhase> createState() => _VoicePhaseState();
}

class _VoicePhaseState extends State<VoicePhase> {
  final _player = AudioPlayer();
  String? _playablePath;
  bool _playing = false;
  StreamSubscription<PlayerState>? _sub;

  @override
  void initState() {
    super.initState();
    final saved = context.read<AppStore>().settings?.voiceNotePath;
    _playablePath = Media.exists(saved) ? Media.resolve(saved!).path : null;
    _sub = _player.playerStateStream.listen((s) {
      final playing =
          s.playing && s.processingState != ProcessingState.completed;
      if (mounted && playing != _playing) setState(() => _playing = playing);
    });
    _startPlayback();
  }

  Future<void> _startPlayback() async {
    final path = _playablePath;
    if (path == null) return;
    try {
      await configurePlaybackSession();
      if (!mounted) {
        return; // the phase may have ended before the session was ready
      }
      await _player.setFilePath(path);
      if (!mounted) return;
      unawaited(_player.play());
    } catch (_) {
      // A broken file should not break the session; the affirmation is still shown.
    }
  }

  Future<void> _replay() async {
    await _player.seek(Duration.zero);
    unawaited(_player.play());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasNote = _playablePath != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.lg,
        children: [
          Text(
            (hasNote ? 'Listen to yourself' : 'Remember').toUpperCase(),
            textAlign: TextAlign.center,
            style: kickerStyle,
          ),
          Text(
            widget.affirmation,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          if (hasNote)
            PrimaryButton(
              variant: ButtonVariant.secondary,
              title: _playing
                  ? 'Playing your voice note…'
                  : 'Play your voice note again',
              disabled: _playing,
              onPressed: _replay,
            )
          else
            const Text(
              'Record a day-one voice note in Settings to hear yourself here.',
              textAlign: TextAlign.center,
              style: mutedSmall,
            ),
        ],
      ),
    );
  }
}
