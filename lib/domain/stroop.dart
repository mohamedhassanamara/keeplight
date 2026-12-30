import 'sos.dart';

enum StroopColor {
  red('RED', 0xFFF87171),
  blue('BLUE', 0xFF60A5FA),
  green('GREEN', 0xFF4ADE80),
  yellow('YELLOW', 0xFFFACC15);

  const StroopColor(this.word, this.argb);
  final String word;
  final int argb;
}

class StroopRound {
  const StroopRound({required this.word, required this.ink});
  final StroopColor word; // what the text says
  final StroopColor ink; // the color it is drawn in (the correct answer)
}

StroopColor _pick(RandomSource random) {
  const all = StroopColor.values;
  final i = (random() * all.length).floor().clamp(0, all.length - 1);
  return all[i];
}

/// [congruentChance]: probability that word and ink match (easy rounds).
StroopRound makeRound([
  RandomSource random = defaultRandom,
  double congruentChance = 0.25,
]) {
  final word = _pick(random);
  if (random() < congruentChance) return StroopRound(word: word, ink: word);
  final ink = _pick(random);
  if (ink != word) return StroopRound(word: word, ink: ink);
  // Same color drawn twice: shift to the next color so the round stays incongruent.
  const all = StroopColor.values;
  return StroopRound(word: word, ink: all[(word.index + 1) % all.length]);
}

bool isCorrect(StroopRound round, StroopColor answer) => answer == round.ink;
