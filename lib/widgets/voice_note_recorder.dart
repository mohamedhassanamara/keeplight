import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../services/media.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import 'common.dart';

const maxVoiceSeconds = 60;

/// Plays through the speaker even with the iPhone's silent switch on.
Future<void> configurePlaybackSession() async {
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());
}

/// Record up to 60 s, preview, keep or discard, replay, re-record, delete.
/// Kept recordings are copied from the cache into documents so the OS cannot purge them.
class VoiceNoteRecorder extends StatefulWidget {
  const VoiceNoteRecorder({super.key});

  @override
  State<VoiceNoteRecorder> createState() => _VoiceNoteRecorderState();
}

class _VoiceNoteRecorderState extends State<VoiceNoteRecorder> {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  StreamSubscription<bool>? _playingSub;

  bool _recording = false;
  bool _playing = false;
  bool _busy = false;
  int _seconds = 0;
  Timer? _ticker;
  String? _pendingPath; // fresh recording in cache

  @override
  void initState() {
    super.initState();
    _playingSub = _player.playerStateStream
        .map((s) => s.playing && s.processingState != ProcessingState.completed)
        .distinct()
        .listen((p) {
          if (mounted) setState(() => _playing = p);
        });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _playingSub?.cancel();
    _player.dispose();
    if (_recording) _recorder.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (!mounted) return;
    if (!status.isGranted) {
      if (status.isPermanentlyDenied) {
        final open = await confirmDialog(
          context,
          title: 'Microphone is off',
          message: 'Turn on microphone access for Intercept in Settings.',
          confirmLabel: 'Open Settings',
        );
        if (open) await openAppSettings();
      } else {
        await infoDialog(
          context,
          'Microphone needed',
          'Intercept needs the microphone only to record your voice note.',
        );
      }
      return;
    }
    await _player.stop();
    Media.deleteTemp(_pendingPath);
    final path = Media.tempFile('voice', '.m4a');
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
      path: path,
    );
    setState(() {
      _pendingPath = null;
      _recording = true;
      _seconds = 0;
    });
    final started = DateTime.now();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final s = DateTime.now().difference(started).inSeconds;
      if (s >= maxVoiceSeconds) {
        _stopRecording(); // the 60-second limit
      } else if (s != _seconds) {
        setState(() => _seconds = s);
      }
    });
  }

  Future<void> _stopRecording() async {
    _ticker?.cancel();
    _ticker = null;
    final path = await _recorder.stop();
    await configurePlaybackSession();
    if (!mounted) return;
    setState(() {
      _recording = false;
      _pendingPath = path;
    });
  }

  Future<void> _play(String absolutePath) async {
    await configurePlaybackSession();
    await _player.setFilePath(absolutePath);
    await _player.seek(Duration.zero);
    unawaited(_player.play());
  }

  Future<void> _keep() async {
    final pending = _pendingPath;
    if (pending == null) return;
    final store = context.read<AppStore>();
    setState(() => _busy = true);
    try {
      await _player.stop();
      final relative = await Media.importIntoDocuments(
        pending,
        'voice',
        'day-one',
      );
      final previous = store.settings?.voiceNotePath;
      await store.saveSettings((s) => s.copyWith(voiceNotePath: relative));
      Media.deleteDocumentFile(previous);
      if (mounted) setState(() => _pendingPath = null);
    } catch (e) {
      if (mounted) {
        await infoDialog(context, 'Could not save the recording', '$e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard() async {
    await _player.stop();
    Media.deleteTemp(_pendingPath);
    setState(() => _pendingPath = null);
  }

  Future<void> _removeSaved(String savedPath) async {
    final store = context.read<AppStore>();
    final ok = await confirmDialog(
      context,
      title: 'Delete your voice note?',
      message: 'SOS sessions will show the written affirmation instead.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await _player.stop();
    Media.deleteDocumentFile(savedPath);
    await store.saveSettings((s) => s.copyWith(voiceNotePath: null));
  }

  Widget _box(List<Widget> children) => Container(
    padding: const EdgeInsets.all(Spacing.md),
    decoration: BoxDecoration(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(Radii.md),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final savedPath = context.select<AppStore, String?>(
      (s) => s.settings?.voiceNotePath,
    );

    if (_recording) {
      return _box([
        Semantics(
          liveRegion: true,
          child: Text(
            '● Recording ${_seconds}s / ${maxVoiceSeconds}s',
            style: const TextStyle(
              color: AppColors.danger,
              fontSize: FontSizes.body,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
        ),
        PrimaryButton(
          variant: ButtonVariant.danger,
          title: 'Stop',
          onPressed: _stopRecording,
        ),
      ]);
    }

    final pending = _pendingPath;
    if (pending != null) {
      return _box([
        const Text('New recording ready.', style: bodyText),
        PrimaryButton(
          variant: ButtonVariant.secondary,
          title: _playing ? 'Playing…' : 'Play preview',
          onPressed: () => _play(pending),
        ),
        Row(
          spacing: Spacing.md,
          children: [
            Expanded(
              child: PrimaryButton(
                variant: ButtonVariant.secondary,
                title: 'Discard',
                onPressed: _discard,
              ),
            ),
            Expanded(
              child: PrimaryButton(
                title: _busy ? 'Saving…' : 'Keep',
                disabled: _busy,
                onPressed: _keep,
              ),
            ),
          ],
        ),
      ]);
    }

    if (savedPath != null && Media.exists(savedPath)) {
      return _box([
        const Text('Your voice note is saved on this phone.', style: bodyText),
        PrimaryButton(
          variant: ButtonVariant.secondary,
          title: _playing ? 'Playing…' : 'Play',
          onPressed: () => _play(Media.resolve(savedPath).path),
        ),
        Row(
          spacing: Spacing.md,
          children: [
            Expanded(
              child: PrimaryButton(
                variant: ButtonVariant.secondary,
                title: 'Re-record',
                onPressed: _startRecording,
              ),
            ),
            Expanded(
              child: PrimaryButton(
                variant: ButtonVariant.danger,
                title: 'Delete',
                onPressed: () => _removeSaved(savedPath),
              ),
            ),
          ],
        ),
      ]);
    }

    return _box([
      const Text(
        'Up to $maxVoiceSeconds seconds. Tell your future self why you are doing this and how good today feels.',
        style: bodyText,
      ),
      PrimaryButton(title: 'Record voice note', onPressed: _startRecording),
    ]);
  }
}
