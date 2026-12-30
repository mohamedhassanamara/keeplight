import 'sos.dart';

enum Side { left, right }

class NumberRound {
  const NumberRound({
    required this.left,
    required this.right,
    required this.bigSide,
  });
  final int left; // 1-9
  final int right; // 1-9, never equal to left
  final Side bigSide; // which digit is PRINTED larger
}

/// Most rounds print the smaller value in the bigger font, creating interference.
NumberRound makeNumberRound([
  RandomSource random = defaultRandom,
  double congruentChance = 0.25,
]) {
  final left = 1 + (random() * 9).floor().clamp(0, 8);
  var right = 1 + (random() * 9).floor().clamp(0, 8);
  if (right == left) right = left == 9 ? 1 : left + 1;
  final largerValueSide = left > right ? Side.left : Side.right;
  final smallerValueSide = largerValueSide == Side.left
      ? Side.right
      : Side.left;
  return NumberRound(
    left: left,
    right: right,
    bigSide: random() < congruentChance ? largerValueSide : smallerValueSide,
  );
}

/// The correct answer is the larger VALUE, whatever its printed size.
Side correctSide(NumberRound round) =>
    round.left > round.right ? Side.left : Side.right;
