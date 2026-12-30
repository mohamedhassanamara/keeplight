import 'dart:async';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/format.dart';
import '../../services/media.dart';

/// A recording the user pressed play on is meant to be heard, so it plays
/// even with the silent switch on. The app's own sounds never do.
Future<void> _outLoud() async => (await AudioSession.instance).configure(
  const AudioSessionConfiguration.speech(),
);

/// Plays one recording: a round button and a line that fills.
class AudioLine extends StatefulWidget {
  const AudioLine({super.key, required this.path, this.large = false});

  /// Absolute.
  final String path;
  final bool large;

  @override
  State<AudioLine> createState() => _AudioLineState();
}

class _AudioLineState extends State<AudioLine> {
  final _player = AudioPlayer(handleAudioSessionActivation: true);
  final _subs = <StreamSubscription<Object?>>[];
  Duration _length = Duration.zero, _at = Duration.zero;
  bool _playing = false, _broken = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
    _subs
      ..add(_player.positionStream.listen((d) => _set(() => _at = d)))
      ..add(
        _player.playerStateStream.listen((s) {
          final done = s.processingState == ProcessingState.completed;
          _set(() => _playing = s.playing && !done);
          if (done) {
            unawaited(_player.pause());
            unawaited(_player.seek(Duration.zero));
            unawaited(Feel.ambient());
          }
        }),
      );
  }

  void _set(VoidCallback f) {
    if (mounted) setState(f);
  }

  Future<void> _open() async {
    try {
      final d = await _player.setFilePath(widget.path);
      _set(() => _length = d ?? Duration.zero);
    } catch (_) {
      _set(() => _broken = true);
    }
  }

  Future<void> _toggle() async {
    if (_playing) return _player.pause();
    Feel.hush();
    await _outLoud();
    unawaited(_player.play());
  }

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_player.dispose());
    unawaited(Feel.ambient());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_broken) {
      return Note(tr('This recording can’t be opened.'), icon: Ic.warning);
    }
    final c = context.c;
    final size = widget.large ? 84.0 : 52.0;
    final total = math.max(1, _length.inMilliseconds);
    final button = Press(
      label: _playing ? tr('Pause') : tr('Play'),
      onTap: () => unawaited(_toggle()),
      scale: .92,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.light),
        child: AnimatedSwitcher(
          duration: Motion.quick,
          child: Icon(
            _playing ? Ic.pause : Ic.play,
            key: ValueKey(_playing),
            size: size * .42,
            color: c.onLight,
          ),
        ),
      ),
    );
    final line = Row(
      spacing: 12,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              child: ColoredBox(
                color: c.line,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: (_at.inMilliseconds / total).clamp(0, 1),
                  child: ColoredBox(color: c.light),
                ),
              ),
            ),
          ),
        ),
        Text(
          clock(_playing ? _at.inSeconds : _length.inSeconds),
          style: Type.label.copyWith(color: c.muted),
        ),
      ],
    );
    return widget.large
        ? Column(spacing: 20, children: [button, line])
        : Row(
            spacing: 16,
            children: [
              button,
              Expanded(child: line),
            ],
          );
  }
}

String clock(int s) => '${s ~/ 60}:${pad2(s % 60)}';

/// Records up to a minute: press, speak, listen, keep.
class Recorder extends StatefulWidget {
  const Recorder({super.key, required this.folder, required this.onKeep});

  /// The media folder it is kept in: "voice" or "reasons".
  final String folder;
  final Future<void> Function(String relativePath) onKeep;

  @override
  State<Recorder> createState() => _RecorderState();
}

enum _Ask { none, denied, blocked }

class _RecorderState extends State<Recorder> {
  static const _limit = 60;
  final _recorder = AudioRecorder();
  StreamSubscription<Amplitude>? _levels;
  final _bars = List.filled(28, .06, growable: true);
  Timer? _tick;
  int _seconds = 0;
  bool _on = false, _busy = false, _kept = false;
  String? _take;
  _Ask _ask = _Ask.none;

  Future<void> _start() async {
    final status = await Permission.microphone.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(
        () => _ask = status.isPermanentlyDenied ? _Ask.blocked : _Ask.denied,
      );
      return;
    }
    Media.deleteTemp(_take);
    try {
      await _recorder.start(
        const RecordConfig(numChannels: 1),
        path: Media.tempFile('take', '.m4a'),
      );
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          tr('The microphone is busy. Try again in a moment.'),
        );
      }
      return;
    }
    Feel.medium();
    _levels = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 90))
        .listen((a) {
          if (!mounted) return;
          setState(() {
            _bars
              ..removeAt(0)
              ..add(((a.current + 48) / 48).clamp(.06, 1));
          });
        });
    final from = DateTime.now();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final s = DateTime.now().difference(from).inSeconds;
      if (s >= _limit) {
        unawaited(_stop());
      } else if (s != _seconds) {
        setState(() => _seconds = s);
      }
    });
    setState(() {
      _on = true;
      _take = null;
      _seconds = 0;
      _ask = _Ask.none;
    });
  }

  Future<void> _stop() async {
    _tick?.cancel();
    await _levels?.cancel();
    final path = await _recorder.stop();
    Feel.light();
    unawaited(Feel.ambient());
    if (mounted) {
      setState(() {
        _on = false;
        _take = path;
      });
    }
  }

  Future<void> _keep() async {
    setState(() => _busy = true);
    try {
      final path = await Media.importIntoDocuments(
        _take!,
        widget.folder,
        'note',
      );
      _kept = true;
      await widget.onKeep(path);
      feelDone();
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showToast(context, tr('Could not save it. Is the phone full?'));
      }
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(_levels?.cancel());
    if (_on) unawaited(_recorder.cancel());
    unawaited(_recorder.dispose());
    if (!_kept) Media.deleteTemp(_take);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Swap(
      child: _take != null
          ? Column(
              key: const ValueKey('take'),
              spacing: 16,
              children: [
                AudioLine(path: _take!, key: ValueKey(_take)),
                LampButton(
                  tr('Keep this one'),
                  onTap: _busy ? null : () => unawaited(_keep()),
                ),
                TextAction(
                  tr('Record again'),
                  onTap: () => unawaited(_start()),
                ),
              ],
            )
          : Column(
              key: const ValueKey('record'),
              spacing: 16,
              children: [
                SizedBox(
                  height: 56,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      for (final b in _bars)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 90),
                          width: 5,
                          height: 6 + 50 * (_on ? b : 0),
                          decoration: BoxDecoration(
                            color: _on ? c.light : c.line,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
                Press(
                  label: _on ? tr('Stop recording') : tr('Record'),
                  scale: .92,
                  onTap: () => unawaited(_on ? _stop() : _start()),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.light,
                    ),
                    child: Icon(
                      _on ? Ic.stop : Ic.voice,
                      size: 38,
                      color: c.onLight,
                    ),
                  ),
                ),
                Text(
                  _on ? clock(_seconds) : tr('Up to one minute'),
                  style: Type.label.copyWith(color: c.muted),
                ),
                if (_ask != _Ask.none) ...[
                  Note(
                    tr(
                      'Keeplight can’t use the microphone. It is only needed for this, and recordings stay on this phone.',
                    ),
                    icon: Ic.voice,
                  ),
                  if (_ask == _Ask.blocked)
                    SoftButton(
                      tr('Open phone settings'),
                      onTap: () => unawaited(openAppSettings()),
                    ),
                ],
              ],
            ),
    );
  }
}
