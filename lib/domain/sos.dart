import 'dart:math' as math;

/// The three minutes. Everything on screen, in the hand and in the ear is
/// read from the same elapsed time, so nothing can drift apart.
const roundMs = 180000;
const inhaleMs = 4000;
const exhaleMs = 6000;
const breathMs = inhaleMs + exhaleMs;

class Breath {
  const Breath(this.inhale, this.level, this.cycle, this.secondsLeft);
  final bool inhale;

  /// 0 empty, 1 full.
  final double level;
  final int cycle;
  final int secondsLeft;
}

double _soft(double t) => .5 - .5 * math.cos(t.clamp(0, 1) * math.pi);

Breath breathAt(int ms) {
  final cycle = ms ~/ breathMs, at = ms % breathMs;
  return at < inhaleMs
      ? Breath(
          true,
          _soft(at / inhaleMs),
          cycle,
          ((inhaleMs - at) / 1000).ceil(),
        )
      : Breath(
          false,
          1 - _soft((at - inhaleMs) / exhaleMs),
          cycle,
          ((breathMs - at) / 1000).ceil(),
        );
}

/// How strong the storm looks: there from the start, at its peak a little
/// before the middle, low at the end. It never claims to be over by itself.
double stormAt(int ms, {int round = 0}) {
  final t = (ms / roundMs).clamp(0.0, 1.0);
  final from = round == 0 ? .32 : .55;
  return t < .42
      ? from + (1 - from) * _soft(t / .42)
      : 1 - .8 * _soft((t - .42) / .58);
}

/// The signal flags of the focus game. Each has its own shape, so colour is
/// never the only difference.
enum Flag { sun, wave, stone, leaf }

class FlagRound {
  const FlagRound(this.word, this.flag);

  /// What the text claims, and what the flag is.
  final Flag word, flag;
}

/// Mostly the word and the flag disagree: that is what takes the attention.
FlagRound nextFlag(math.Random r, [FlagRound? last]) {
  final all = [...Flag.values]..remove(last?.flag);
  final flag = all[r.nextInt(all.length)];
  if (r.nextDouble() < .2) return FlagRound(flag, flag);
  final others = [...Flag.values]..remove(flag);
  return FlagRound(others[r.nextInt(others.length)], flag);
}

/// Repeat the lanterns: a row that grows by one each time it is right, and is
/// one shorter, not over, when it is not.
class LanternGame {
  LanternGame([math.Random? random]) : _r = random ?? math.Random() {
    row = [for (var i = 0; i < 3; i++) _r.nextInt(4)];
  }
  final math.Random _r;
  late List<int> row;
  int at = 0;
  int best = 0;

  /// true: right; false: not this one; null: the row is complete.
  bool? press(int i) {
    if (i != row[at]) {
      row = [
        for (var j = 0; j < math.max(2, row.length - 1); j++) _r.nextInt(4),
      ];
      at = 0;
      return false;
    }
    if (++at < row.length) return true;
    best = math.max(best, row.length);
    row = [...row, _r.nextInt(4)];
    at = 0;
    return null;
  }
}
