import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/domain/analytics.dart';
import 'package:intercept/domain/calc.dart';
import 'package:intercept/domain/echo.dart';
import 'package:intercept/domain/milestones.dart';
import 'package:intercept/domain/number_stroop.dart';
import 'package:intercept/domain/quit_time.dart';
import 'package:intercept/domain/reminders.dart';
import 'package:intercept/domain/settings_draft.dart';
import 'package:intercept/domain/sos.dart';
import 'package:intercept/domain/stroop.dart';
import 'package:intercept/domain/time.dart';
import 'package:intercept/domain/tips.dart';
import 'package:intercept/domain/types.dart';
import 'package:intercept/domain/wishlist.dart';

// A fixed local "now": 14 Nov 2026, 12:00.
final nowMs = DateTime(2026, 11, 14, 12).millisecondsSinceEpoch;

Settings settings({
  int? quitAt,
  double cigsPerDay = 20,
  double packPrice = 10,
  int cigsPerPack = 20,
}) => defaultSettings.copyWith(
  quitAt: quitAt ?? nowMs - 10 * dayMs,
  cigsPerDay: cigsPerDay,
  packPrice: packPrice,
  cigsPerPack: cigsPerPack,
  onboarded: true,
);

CravingEvent event(EventType type, int at, {int cigarettes = 0}) =>
    CravingEvent(
      type: type,
      at: at,
      cigarettes: cigarettes,
      source: EventSource.manual,
    );

/// A random source that replays [values] in order.
RandomSource seq(List<double> values) {
  var i = 0;
  return () => values[i++ % values.length];
}

void main() {
  group('computeProgress', () {
    test('computes time, avoided cigarettes and money with no events', () {
      final p = computeProgress(settings(), const [], nowMs);
      expect(p.elapsedMs, 10 * dayMs);
      expect(p.avoidedCigarettes, closeTo(200, 1e-9));
      expect(p.moneySaved, closeTo(100, 1e-9));
      expect(p.smokeFreePct, 100);
      expect(p.cravingsFaced, 0);
    });

    test('subtracts slips without ever resetting elapsed time', () {
      final p = computeProgress(settings(), [
        event(EventType.slip, nowMs - dayMs, cigarettes: 2),
        event(EventType.resisted, nowMs - hourMs),
      ], nowMs);
      expect(p.elapsedMs, 10 * dayMs);
      expect(p.smokedCigarettes, 2);
      expect(p.avoidedCigarettes, closeTo(198, 1e-9));
      expect(p.smokeFreePct, closeTo(99, 1e-9));
      expect((p.resisted, p.slips, p.cravingsFaced), (1, 1, 2));
    });

    test('floors the denominator at one day so an early slip is not 0%', () {
      final s = settings(quitAt: nowMs - hourMs);
      final p = computeProgress(s, [
        event(EventType.slip, nowMs - 1000, cigarettes: 1),
      ], nowMs);
      expect(p.smokeFreePct, closeTo(95, 1e-9));
    });

    test('ignores events logged before the quit time', () {
      final s = settings();
      final p = computeProgress(s, [
        event(EventType.slip, s.quitAt - 1, cigarettes: 5),
      ], nowMs);
      expect(p.smokedCigarettes, 0);
      expect(p.slips, 0);
    });

    test('returns zero elapsed time if the clock is before the quit time', () {
      final p = computeProgress(
        settings(quitAt: nowMs + hourMs),
        const [],
        nowMs,
      );
      expect(p.elapsedMs, 0);
      expect(p.avoidedCigarettes, 0);
    });
  });

  group('formatPercent', () {
    test('rounds down so a slip never shows 100%', () {
      expect(formatPercent(99.99), '99.9%');
      expect(formatPercent(98.86), '98.8%');
    });
    test(
      'shows 100% only for a perfect record',
      () => expect(formatPercent(100), '100%'),
    );
  });

  group('milestones', () {
    test('is sorted by time', () {
      for (var i = 1; i < milestones.length; i++) {
        expect(milestones[i].offsetMs, greaterThan(milestones[i - 1].offsetMs));
      }
    });
    test('every milestone cites at least one source', () {
      for (final m in milestones) {
        expect(m.sources, isNotEmpty, reason: m.id);
      }
    });
    test('reports progress toward the first milestone', () {
      final p = nextMilestone(10 * minuteMs)!;
      expect(p.next.id, 'm20');
      expect(p.fraction, closeTo(0.5, 1e-9));
      expect(p.remainingMs, 10 * minuteMs);
    });
    test('unlocks exactly at the offset', () {
      final m = findMilestone('h8')!;
      expect(isUnlocked(m, m.offsetMs - 1), isFalse);
      expect(isUnlocked(m, m.offsetMs), isTrue);
    });
    test(
      'returns null after the last milestone',
      () => expect(nextMilestone(6 * yearMs), isNull),
    );
  });

  group('dailyCounts', () {
    test('creates one bucket per day ending today, oldest first', () {
      final buckets = dailyCounts(const [], 7, nowMs);
      expect(buckets, hasLength(7));
      expect(buckets.last.dayStart, startOfLocalDay(nowMs));
      expect(buckets.first.label, '8/11');
    });
    test('puts events in their local day and ignores older ones', () {
      final buckets = dailyCounts(
        [
          event(EventType.resisted, nowMs),
          event(EventType.slip, nowMs - dayMs, cigarettes: 1),
          event(EventType.resisted, nowMs - 30 * dayMs),
        ],
        7,
        nowMs,
      );
      expect(buckets.last.resisted, 1);
      expect(buckets[buckets.length - 2].slips, 1);
      expect(summarize(buckets).resisted + summarize(buckets).slips, 2);
    });
  });

  group('hourlyHazard and peakHour', () {
    test('counts by local hour and finds the peak', () {
      final at13 = DateTime(2026, 11, 14, 13, 5).millisecondsSinceEpoch;
      final at8 = DateTime(2026, 11, 14, 8).millisecondsSinceEpoch;
      final hours = hourlyHazard([
        event(EventType.resisted, at13),
        event(EventType.slip, at13 + minuteMs, cigarettes: 1),
        event(EventType.resisted, at8),
      ], 0);
      expect(hours[13].total, 2);
      expect(peakHour(hours)!.hour, 13);
    });
    test(
      'has no peak when nothing is logged',
      () => expect(peakHour(hourlyHazard(const [], 0)), isNull),
    );
  });

  group('makeDemoEvents', () {
    test(
      'is deterministic with a fixed random source and never in the future',
      () {
        final a = makeDemoEvents(nowMs, 30, seq([0.1, 0.5, 0.9, 0.3]));
        final b = makeDemoEvents(nowMs, 30, seq([0.1, 0.5, 0.9, 0.3]));
        expect(a.map((e) => e.at).toList(), b.map((e) => e.at).toList());
        expect(a.every((e) => e.at <= nowMs), isTrue);
        expect(a, isNotEmpty);
      },
    );
  });

  group('color Stroop', () {
    test(
      'makes a congruent round when the second draw is under the chance',
      () {
        final r = makeRound(seq([0.0, 0.1]));
        expect(r.word, r.ink);
      },
    );
    test('never repeats the word color in an incongruent round', () {
      // word = red (0.0), not congruent (0.9), ink draws red again (0.0) → shifted.
      final r = makeRound(seq([0.0, 0.9, 0.0]));
      expect(r.word, StroopColor.red);
      expect(r.ink, isNot(StroopColor.red));
      expect(isCorrect(r, r.ink), isTrue);
    });
  });

  group('number Stroop', () {
    test('prints the smaller value larger in incongruent rounds', () {
      final r = makeNumberRound(
        seq([0.0, 0.9, 0.9]),
      ); // left 1, right 9, incongruent
      expect((r.left, r.right), (1, 9));
      expect(correctSide(r), Side.right);
      expect(r.bigSide, Side.left);
    });
  });

  group('allocateSavings', () {
    const coffee = WishItem(id: 1, title: 'Coffee', price: 3, createdAt: 0);
    const shoes = WishItem(id: 2, title: 'Shoes', price: 90, createdAt: 0);

    test('fills the cheapest item first', () {
      final p = allocateSavings(10, [shoes, coffee]);
      expect(p.first.item.id, 1);
      expect(p.first.affordable, isTrue);
      expect(p.last.allocated, closeTo(7, 1e-9));
      expect(p.last.remaining, closeTo(83, 1e-9));
    });
    test('handles zero or negative savings', () {
      final p = allocateSavings(-5, [coffee]);
      expect(p.single.allocated, 0);
      expect(p.single.affordable, isFalse);
    });
  });

  group('danger window arithmetic', () {
    const w = DangerWindow(
      id: 'x',
      label: 'X',
      hour: 7,
      minute: 30,
      enabled: true,
    );
    test('shifts within the day', () {
      final s = shiftWindow(w, 15);
      expect((s.hour, s.minute), (7, 45));
    });
    test('wraps around midnight in both directions', () {
      final early = shiftWindow(w.copyWith(hour: 0, minute: 10), -15);
      expect((early.hour, early.minute), (23, 55));
      final late = shiftWindow(w.copyWith(hour: 23, minute: 50), 15);
      expect((late.hour, late.minute), (0, 5));
    });
    test('schedules reminders 10 minutes early', () {
      final t = reminderTime(w);
      expect((t.hour, t.minute), (7, 20));
    });
  });

  group('quit time', () {
    test('never returns a future quit time', () {
      expect(computeQuitAt(nowMs, 0, 23, 55), nowMs);
    });
    test('round-trips through split and compute', () {
      final q = computeQuitAt(nowMs, 3, 8, 15);
      final parts = splitQuitAt(q, nowMs);
      expect((parts.daysAgo, parts.hour, parts.minute), (3, 8, 15));
    });
  });

  group('settings validation', () {
    final base = draftFromSettings(settings());
    test('accepts a comma as decimal separator', () {
      final d = base.copyWith(priceText: '9,50');
      expect(validateDraft(d), isNull);
      expect(applyDraft(settings(), d).packPrice, 9.5);
    });
    test('rejects a missing or absurd price', () {
      expect(validateDraft(base.copyWith(priceText: '')), isNotNull);
      expect(validateDraft(base.copyWith(priceText: '5000')), isNotNull);
    });
  });

  group('time formatting', () {
    test('formats elapsed and countdowns', () {
      expect(
        formatElapsed(3 * dayMs + 4 * hourMs + 12 * minuteMs + 9000),
        '3d 04:12:09',
      );
      expect(formatCountdown(2 * dayMs + 4 * hourMs), '2d 4h');
      expect(formatCountdown(4 * minuteMs + 5000), '4m 05s');
    });
    test('SOS phases split the 180 s session', () {
      expect(sosPhaseAt(0), SosPhase.breathe);
      expect(sosPhaseAt(60000), SosPhase.focus);
      expect(sosPhaseAt(179999), SosPhase.voice);
    });
  });

  group('echo game', () {
    test('a correct sequence grows by one and records the best length', () {
      final g = EchoGame(random: () => 0.1); // always pad 0
      expect(g.length, echoStartLength);
      expect(g.press(0), EchoResult.progress);
      expect(g.press(0), EchoResult.complete);
      expect(g.length, echoStartLength + 1);
      expect(g.best, echoStartLength);
      expect(g.position, 0);
    });
    test(
      'a wrong tap restarts with a shorter sequence, never below the start',
      () {
        final g = EchoGame(random: () => 0.1);
        g
          ..press(0)
          ..press(0); // now length 3
        expect(g.press(3), EchoResult.wrong);
        expect(g.length, echoStartLength);
        expect(g.press(2), EchoResult.wrong);
        expect(g.length, echoStartLength);
      },
    );
  });

  group('tips', () {
    test('one tip per day, stable for the whole day', () {
      expect(
        tipForDay(DateTime(2026, 3, 1, 8)),
        tipForDay(DateTime(2026, 3, 1, 23)),
      );
      expect(dailyTips, contains(tipForDay(DateTime(2027, 1, 1))));
    });
    test('greeting follows the clock', () {
      expect(greetingFor(DateTime(2026, 1, 1, 9)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 23)), 'Good night');
    });
  });
}
