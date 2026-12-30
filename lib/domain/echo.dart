import 'sos.dart';

/// "Echo": watch a sequence of pads light up, then repeat it.
/// Pure state so it is unit-testable; the widget only animates it.
const echoPadCount = 4;
const echoStartLength = 2;
const echoMaxLength = 12;

enum EchoResult { progress, complete, wrong }

class EchoGame {
  EchoGame({this.random = defaultRandom}) {
    _sequence = List.generate(echoStartLength, (_) => _pad());
  }

  final RandomSource random;
  late List<int> _sequence;
  int _input = 0;
  int _best = 0;

  List<int> get sequence => List.unmodifiable(_sequence);
  int get length => _sequence.length;
  int get position => _input;
  int get best => _best;

  int _pad() => (random() * echoPadCount).floor().clamp(0, echoPadCount - 1);

  /// Registers a tap on [pad]. On `complete` the sequence grows by one;
  /// on `wrong` it shrinks by one (never below the start length) and restarts.
  EchoResult press(int pad) {
    if (pad != _sequence[_input]) {
      final next = (_sequence.length - 1).clamp(echoStartLength, echoMaxLength);
      _sequence = List.generate(next, (_) => _pad());
      _input = 0;
      return EchoResult.wrong;
    }
    _input++;
    if (_input < _sequence.length) return EchoResult.progress;
    if (_sequence.length > _best) _best = _sequence.length;
    if (_sequence.length < echoMaxLength) _sequence = [..._sequence, _pad()];
    _input = 0;
    return EchoResult.complete;
  }
}
