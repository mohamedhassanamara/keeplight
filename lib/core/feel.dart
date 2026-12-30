import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'motion.dart';

/// Short sounds, made by tool/make_sounds.py.
enum Sfx { tap, lantern, storm, place, rank, coin, done, soft }

/// Touch, sound and voice, in one place.
///
/// Sound uses the "ambient" session: it follows the silent switch and mixes
/// with the user's music. Everything the voice says is also on screen.
abstract final class Feel {
  static const _native = MethodChannel('intercept/native');

  static bool haptics = true;
  static bool sounds = true;
  static bool voice = true;

  static final _players = <Sfx, AudioPlayer>{};
  static AudioPlayer? _speaker;
  static AudioPlayer? _wind;
  static bool _windOn = false;
  static bool _ready = false;
  static int _turn = 0;

  /// Listens to the system and loads the sounds. Never needed for the first
  /// frame, never throws.
  static Future<void> prepare() async {
    if (_ready) return;
    _ready = true;
    await _quietly(() async {
      Motion.lowPower.value =
          await _native.invokeMethod<bool>('lowPower') ?? false;
    });
    await _quietly(ambient);
    for (final s in Sfx.values) {
      await _quietly(() async {
        final p = AudioPlayer(handleAudioSessionActivation: false);
        await p.setAsset('assets/sounds/${s.name}.m4a');
        _players[s] = p;
      });
    }
  }

  static Future<void> refreshPower() => _quietly(() async {
    Motion.lowPower.value =
        await _native.invokeMethod<bool>('lowPower') ?? false;
  });

  /// Back to quiet, polite audio after a recording.
  static Future<void> ambient() async {
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.ambient,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.sonification,
          usage: AndroidAudioUsage.assistanceSonification,
        ),
        androidAudioFocusGainType:
            AndroidAudioFocusGainType.gainTransientMayDuck,
      ),
    );
  }

  static Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {
      // No audio route, no vibrator, a test: the screen says it all.
    }
  }

  static void play(Sfx s, {double volume = 1}) {
    final p = _players[s];
    if (!sounds || p == null) return;
    unawaited(
      _quietly(() async {
        await p.setVolume(volume);
        await p.seek(Duration.zero);
        await p.play();
      }),
    );
  }

  /// Wind and rain under a storm. [level] 0 to 1.
  static void wind(double level) {
    if (!sounds && !_windOn) return;
    unawaited(
      _quietly(() async {
        final p = _wind ??= AudioPlayer(handleAudioSessionActivation: false);
        if (!_windOn && level > 0) {
          _windOn = true;
          await p.setAsset('assets/sounds/wind.m4a');
          await p.setLoopMode(LoopMode.one);
          await p.setVolume(0);
          unawaited(p.play());
        }
        await p.setVolume(sounds ? level * .5 : 0);
        if (level <= 0 && _windOn) {
          _windOn = false;
          await p.stop();
        }
      }),
    );
  }

  /// Speaks a recorded line of assets/voice. A newer line replaces an older.
  static void say(String clip) {
    if (!voice) return;
    final turn = ++_turn;
    unawaited(
      _quietly(() async {
        final p = _speaker ??= AudioPlayer(handleAudioSessionActivation: false);
        await p.setAsset('assets/voice/$clip.m4a');
        if (turn == _turn) await p.play();
      }),
    );
  }

  static void hush() {
    _turn++;
    unawaited(_quietly(() async => _speaker?.stop()));
  }

  // -------------------------------------------------------------- touch

  static void _tapWith(Future<void> Function() f) {
    if (haptics) unawaited(_quietly(f));
  }

  static void tap() => _tapWith(HapticFeedback.selectionClick);
  static void light() => _tapWith(HapticFeedback.lightImpact);
  static void medium() => _tapWith(HapticFeedback.mediumImpact);

  /// A swell that lasts as long as the breath: [from] and [to] are strengths.
  /// Falls back to one soft tap where the phone cannot do it.
  static void swell(int ms, double from, double to) => _tapWith(() async {
    final done = await _native.invokeMethod<bool>('swell', {
      'ms': ms,
      'from': from,
      'to': to,
    });
    if (done != true) await HapticFeedback.lightImpact();
  });

  /// Two soft taps: something good settled.
  static void settle() => _tapWith(() async {
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 130));
    await HapticFeedback.lightImpact();
  });

  static void stopTouch() =>
      unawaited(_quietly(() => _native.invokeMethod<void>('stopSwell')));
}
