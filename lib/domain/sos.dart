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

/// How often a stone touches the water, from the speed of the flick in
/// pixels a second. Any real flick skips at least twice.
int skips(double speed) => (1 + speed / 330).round().clamp(2, 11);

/// A picture drawn from star to star in one line. Places are parts of a
/// square, from the top left.
class Constellation {
  const Constellation(this.name, this.stars);
  final String name;
  final List<(double, double)> stars;
}

const constellations = [
  Constellation('boat', [
    (.1, .66), (.46, .66), (.46, .06), (.84, .56), (.46, .56), //
    (.46, .66), (.92, .66), (.76, .92), (.24, .92), (.1, .66),
  ]),
  Constellation('gull', [
    (.02, .42), (.2, .24), (.38, .3), (.5, .52), (.62, .3), (.8, .24), //
    (.98, .42),
  ]),
  Constellation('fish', [
    (.06, .5), (.3, .26), (.58, .28), (.78, .5), (.96, .28), (.96, .74), //
    (.78, .5), (.58, .74), (.3, .76), (.06, .5),
  ]),
  Constellation('house', [
    (.2, .92), (.2, .44), (.5, .1), (.8, .44), (.8, .92), (.58, .92), //
    (.58, .62), (.42, .62), (.42, .92), (.2, .92),
  ]),
  Constellation('anchor', [
    (.5, .06), (.5, .32), (.3, .32), (.7, .32), (.5, .32), (.5, .92), //
    (.2, .78), (.1, .54), (.2, .78), (.5, .92), (.8, .78), (.9, .54),
  ]),
  Constellation('whale', [
    (.04, .56), (.16, .34), (.42, .26), (.68, .42), (.82, .36), (.78, .1), //
    (.9, .24), (1, .1), (.94, .46), (.76, .72), (.4, .8), (.12, .74), //
    (.04, .56),
  ]),
];

enum PairStep { first, pair, apart }

/// Six pairs, face down. There is no limit and no count of tries.
class PairsGame {
  PairsGame([math.Random? random])
    : cards = [for (var i = 0; i < 12; i++) i ~/ 2]..shuffle(random);
  final List<int> cards;
  final found = <int>{};
  final _open = <int>[];

  bool get done => found.length == cards.length;
  bool isOpen(int i) => found.contains(i) || _open.contains(i);

  /// Null when that card cannot be opened now.
  PairStep? open(int i) {
    if (isOpen(i) || _open.length > 1) return null;
    _open.add(i);
    if (_open.length == 1) return PairStep.first;
    if (cards[_open[0]] != cards[_open[1]]) return PairStep.apart;
    found.addAll(_open);
    _open.clear();
    return PairStep.pair;
  }

  void close() => _open.clear();
}
