import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:keeplight/domain/game.dart';
import 'package:keeplight/domain/sos.dart';
import 'package:keeplight/domain/types.dart';

void main() {
  test('every game of pairs can be finished, and nothing is ever lost', () {
    for (var seed = 0; seed < 20; seed++) {
      final g = PairsGame(math.Random(seed));
      for (var i = 0; i < 12; i++) {
        if (g.isOpen(i)) continue;
        for (var j = i + 1; j < 12 && !g.found.contains(i); j++) {
          if (g.isOpen(j)) continue;
          final before = g.found.length;
          expect(g.open(i), PairStep.first);
          expect(g.open(i), isNull);
          if (g.open(j) == PairStep.apart) {
            expect(g.open(11), isNull);
            g.close();
          }
          expect(g.found.length, greaterThanOrEqualTo(before));
        }
      }
      expect(g.done, isTrue);
    }
  });

  test('any real flick skips, and a harder one never less', () {
    var last = 0;
    for (var v = 160.0; v < 9000; v += 100) {
      final n = skips(v);
      expect(n, inInclusiveRange(math.max(2, last), 11));
      last = n;
    }
  });

  test('star pictures stay on the sky and every star is a step away', () {
    for (final c in constellations) {
      for (final (i, s) in c.stars.indexed) {
        expect(s.$1, inInclusiveRange(0, 1));
        expect(s.$2, inInclusiveRange(0, 1));
        if (i == 0) continue;
        final p = c.stars[i - 1];
        final d = math.sqrt(
          math.pow(s.$1 - p.$1, 2) + math.pow(s.$2 - p.$2, 2),
        );
        expect(d, greaterThan(.07), reason: '${c.name} $i');
      }
    }
  });

  test('breathing is the first tab, and calling is near', () {
    final order = toolOrder(const []);
    expect(order.first, SosTool.breathe);
    expect(order.indexOf(SosTool.call), lessThan(6));
    expect(order.toSet(), SosTool.values.toSet());
  });
}
