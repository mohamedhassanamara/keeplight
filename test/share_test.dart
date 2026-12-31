import 'package:flutter_test/flutter_test.dart';
import 'package:keeplight/domain/game.dart';
import 'package:keeplight/domain/share.dart';
import 'package:keeplight/domain/time.dart';
import 'package:keeplight/domain/timeline.dart';
import 'package:keeplight/domain/types.dart';

final start = DateTime(2026, 1, 1).millisecondsSinceEpoch;
int day(num d) => start + (d * dayMs).round();

CravingEvent smoke(num d, [int n = 1]) => CravingEvent(
  type: EventType.slip,
  at: day(d),
  cigarettes: n,
  source: EventSource.manual,
);
CravingEvent rode(num d) => CravingEvent(
  type: EventType.resisted,
  at: day(d),
  cigarettes: 0,
  source: EventSource.manual,
);

final usual = defaultSettings.copyWith(cigsPerDay: 20, quitAt: start);

Share share(num d, List<CravingEvent> events) => shareAt(
  settings: usual,
  spans: [QuitSpan(start: start)],
  events: events,
  now: day(d),
);

void main() {
  test('100 only without a single cigarette', () {
    expect(share(30, []).shown, 100);
    expect(share(3000, [smoke(1)]).shown, lessThan(100));
  });

  test('the first two count as they are: 2 of 600', () {
    final s = share(30, [smoke(29), smoke(29.5)]);
    expect(s.expected, 600);
    expect(s.pull, 0);
    expect(s.shown, 99.6);
  });

  test('two more in the same week cost several times as much', () {
    final two = share(30, [smoke(29), smoke(29.2)]);
    final four = share(30, [smoke(29), smoke(29.2), smoke(29.8), smoke(29.9)]);
    final first = 100 - two.percent, second = two.percent - four.percent;
    expect(second, greaterThan(first * 3));
    expect(four.shown, inInclusiveRange(97, 98));
  });

  test('the same four, weeks apart, have no extra', () {
    final s = share(60, [smoke(10), smoke(20), smoke(35), smoke(50)]);
    expect(s.pull, 0);
  });

  test('a good year does not hide a hard week', () {
    final s = share(365, [for (var i = 0; i < 4; i++) smoke(362 + i * .5)]);
    expect(s.shown, lessThan(98.5));
  });

  test('without another cigarette it never falls, and the extra is gone', () {
    final events = [for (var i = 0; i < 6; i++) smoke(20 + i * .3)];
    var last = 0.0;
    for (var d = 22.0; d < 90; d += .5) {
      final p = share(d, events).percent;
      expect(p, greaterThanOrEqualTo(last));
      last = p;
    }
    expect(share(50, events).pull, 0);
  });

  test('one more cigarette never raises it, and it stays in 0..100', () {
    final events = <CravingEvent>[];
    var last = 100.0;
    for (var i = 0; i < 80; i++) {
      events.add(smoke(12 + i * .03));
      final s = share(15, events);
      expect(s.percent, lessThanOrEqualTo(last));
      expect(s.percent, greaterThanOrEqualTo(0));
      expect(s.pull, lessThanOrEqualTo(Share.maxPull));
      last = s.percent;
    }
  });

  test('several at once weigh the same as one after another', () {
    expect(
      share(30, [smoke(29, 4)]).percent,
      closeTo(share(30, [for (var i = 0; i < 4; i++) smoke(29)]).percent, 1e-9),
    );
  });

  test('the coast looks back day by day and ends at today', () {
    final list = coastDays(
      spans: [QuitSpan(start: day(.4))],
      events: [rode(1.5), smoke(2.5), rode(3.2), rode(5.1)],
      returnedAt: {Returned.crab: day(1.5), Returned.gulls: day(4)},
      now: day(5.3),
      daysNow: 4,
    );
    expect(list.map((d) => d.days), [1, 2, 2, 3, 4, 4]);
    expect(list.map((d) => d.lanterns), [0, 1, 1, 2, 2, 3]);
    expect(list[1].returned, [Returned.crab]);
    expect(list[4].returned, [Returned.gulls]);
    expect(list[2].slip, isTrue);
    expect(list.last.at, day(5.3));
  });

  test('nothing to look back on before the quit day', () {
    expect(
      coastDays(
        spans: [QuitSpan(start: day(9))],
        events: const [],
        returnedAt: const {},
        now: day(1),
        daysNow: 0,
      ),
      isEmpty,
    );
  });
}
