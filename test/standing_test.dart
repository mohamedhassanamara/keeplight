import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/domain/milestones.dart';
import 'package:intercept/domain/standing.dart';
import 'package:intercept/domain/time.dart';
import 'package:intercept/domain/types.dart';

int at(int day, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 3, day, hour, minute).millisecondsSinceEpoch;

CravingEvent slip(int t, [int n = 1]) => CravingEvent(
  type: EventType.slip,
  at: t,
  cigarettes: n,
  source: EventSource.manual,
);

final settings = defaultSettings.copyWith(
  cigsPerDay: 10,
  cigsPerPack: 20,
  packPrice: 10,
  onboarded: true,
);

Standing stand(
  int now, {
  List<CravingEvent> events = const [],
  List<QuitSpan>? spans,
  int best = 0,
}) => standingAt(
  settings: settings,
  spans: spans ?? [QuitSpan(start: at(1, 8))],
  events: events,
  now: now,
  bestDays: best,
);

void main() {
  test('a day counts once it is over', () {
    expect(stand(at(1, 23, 59)).smokeFreeDays, 0);
    expect(stand(at(2, 0, 1)).smokeFreeDays, 1);
    expect(stand(at(11, 9)).smokeFreeDays, 10);
  });

  test('logging a slip never lowers the total, whenever it happens', () {
    final events = <CravingEvent>[];
    var shown = 0;
    for (var hour = 9; hour < 24 * 20; hour += 5) {
      final now = at(1) + hour * hourMs;
      if (hour % 35 == 0) events.add(slip(now - minuteMs));
      if (hour % 105 == 0) events.add(slip(now - 40 * hourMs)); // backdated
      final s = stand(now, events: events, best: shown);
      expect(s.smokeFreeDays, greaterThanOrEqualTo(shown));
      shown = s.smokeFreeDays;
    }
  });

  test('a day with a cigarette is not counted, the others are', () {
    final s = stand(at(11, 9), events: [slip(at(5, 21))]);
    expect(s.smokeFreeDays, 9);
    expect(s.runStart, at(5, 21));
    expect(s.runMs, at(11, 9) - at(5, 21));
  });

  test('a cigarette before the quit time does not count', () {
    final s = stand(at(3), events: [slip(at(1, 7))]);
    expect(s.smokeFreeDays, 2);
    expect(s.lastSlipAt, isNull);
  });

  test('money is the baseline minus what was smoked, never below zero', () {
    // Ten days at 10 cigarettes of 0.50 = 50.
    final now = at(1, 8) + 10 * dayMs;
    expect(stand(now).moneySaved, closeTo(50, .6)); // summer time
    expect(
      stand(now, events: [slip(at(4, 12), 6)]).moneySaved,
      closeTo(47, .6),
    );
    expect(stand(now, events: [slip(at(4, 12), 500)]).moneySaved, 0);
    expect(stand(now, events: [slip(at(4, 12), 500)]).avoided, 0);
  });

  test('before the quit date nothing has started', () {
    final s = stand(at(1, 7));
    expect(s.phase, Phase.before);
    expect(s.runMs, 0);
    expect(s.moneySaved, 0);
  });

  test('phases', () {
    expect(stand(at(1, 9)).phase, Phase.first72);
    expect(stand(at(4, 9)).phase, Phase.weeks);
    expect(stand(at(1, 8) + 29 * dayMs).phase, Phase.after);
  });

  test('a new quit date keeps the days of the old one', () {
    final spans = [
      QuitSpan(start: at(1, 8), end: at(10, 12)),
      QuitSpan(start: at(20, 8)),
    ];
    final s = stand(at(23, 9), spans: spans);
    expect(s.smokeFreeDays, 9 + 3);
    expect(s.runStart, at(20, 8));
    // The gap earns no money.
    expect(s.moneySaved, closeTo((9 + 4 / 24 + 3 + 1 / 24) * 5, .5));
    // Choosing a date ahead: the total stays, and it is "before" again.
    final ahead = stand(at(15), spans: spans);
    expect(ahead.smokeFreeDays, 9);
    expect(ahead.phase, Phase.before);
  });

  test('smoking on four of seven days offers a new date', () {
    final three = [
      for (final d in [8, 9, 10]) slip(at(d, 12)),
    ];
    expect(stand(at(11, 9), events: three).smokingAgain, isFalse);
    expect(
      stand(at(11, 9), events: [...three, slip(at(6, 12))]).smokingAgain,
      isTrue,
    );
  });

  test('earned milestones stay, new ones need the clock from the last one', () {
    final earned = {Milestone.m20, Milestone.h8, Milestone.h48};
    expect(newlyReached(earned, 9 * hourMs), isEmpty);
    expect(nextMilestone(earned, 9 * hourMs)!.milestone, Milestone.h72);
    expect(newlyReached(earned, 73 * hourMs), [Milestone.h72]);
  });

  test('a place keeps the date of the first run that reached it', () {
    int reached(List<int> slips) =>
        firstReached(quitAt: 1000, slips: slips, offsetMs: 100, now: 5000);
    expect(reached([]), 1100);
    expect(reached([1500]), 1100, reason: 'reached before the slip');
    expect(reached([1050]), 1150, reason: 'the first run was too short');
    expect(reached([1050, 1090]), 1190);
  });
}
