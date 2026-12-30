import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:keeplight/domain/game.dart';
import 'package:keeplight/domain/standing.dart';
import 'package:keeplight/domain/time.dart';
import 'package:keeplight/domain/types.dart';

final noon = DateTime(2026, 3, 4, 12).millisecondsSinceEpoch;

int earn(List<XpSource> sources) {
  final ledger = <LedgerEntry>[];
  var total = 0;
  for (final (i, s) in sources.indexed) {
    final xp = grantedXp(s, ledger, noon + i);
    total += xp;
    ledger.add(
      LedgerEntry(
        at: noon + i,
        source: s.name,
        ref: '$i',
        xp: xp,
        coins: coinsFor(xp),
      ),
    );
  }
  return total;
}

void main() {
  test('a slip logged honestly earns the same as a craving', () {
    expect(earn([XpSource.slip]), earn([XpSource.craving]));
    expect(
      earn([XpSource.slip, XpSource.debrief]),
      earn([XpSource.craving, XpSource.reflection]),
    );
    expect(earn([XpSource.slip, XpSource.debrief]), earn([XpSource.session]));
  });

  test('smoking never earns more than not smoking', () {
    // For any day with slips, the same day with cravings ridden out instead
    // earns at least as much.
    final r = Random(1);
    const pool = [
      XpSource.session,
      XpSource.craving,
      XpSource.reflection,
      XpSource.slip,
      XpSource.debrief,
    ];
    for (var i = 0; i < 2000; i++) {
      final day = [for (var n = r.nextInt(12); n >= 0; n--) pool[r.nextInt(5)]];
      final without = [
        for (final s in day)
          switch (s) {
            XpSource.slip => XpSource.craving,
            XpSource.debrief => XpSource.reflection,
            _ => s,
          },
      ];
      expect(earn(without), greaterThanOrEqualTo(earn(day)), reason: '$day');
    }
  });

  test('SOS XP is capped for the day and starts again tomorrow', () {
    expect(earn(List.filled(10, XpSource.session)), episodeXpPerDay);
    final yesterday = [
      for (var i = 0; i < 9; i++)
        LedgerEntry(
          at: noon - dayMs,
          source: 'session',
          ref: '$i',
          xp: 25,
          coins: 13,
        ),
    ];
    expect(grantedXp(XpSource.session, yesterday, noon), 25);
  });

  test('ranks rise with XP', () {
    expect(Rank.of(0), Rank.watcher);
    expect(Rank.of(149), Rank.watcher);
    expect(Rank.of(150), Rank.lampHand);
    expect(Rank.of(99999), Rank.coastKeeper);
    expect(Rank.coastKeeper.next, isNull);
  });

  test('three different quests in every situation', () {
    for (final phase in Phase.values) {
      for (final t in <Trigger?>[null, ...Trigger.values]) {
        for (var d = 0; d < 40; d++) {
          for (final plan in [true, false]) {
            final q = questsFor(
              day: startOfLocalDay(noon + d * dayMs),
              phase: phase,
              doneForever: {Quest.voiceNote, Quest.contact, Quest.moneyGoal},
              topTrigger: t,
              hasPlanForTop: plan,
            );
            expect(q.toSet().length, 3);
          }
        }
      }
    }
  });

  CravingEvent craving(int at, Trigger t, {bool slip = false}) => CravingEvent(
    type: slip ? EventType.slip : EventType.resisted,
    at: at,
    cigarettes: slip ? 1 : 0,
    trigger: t,
    source: EventSource.sos,
  );

  test('the storm comes from the hardest trigger and only gets weaker', () {
    final week = startOfLocalWeek(noon);
    final before = [
      for (var i = 1; i < 5; i++) craving(week - i * dayMs, Trigger.stress),
      craving(week - dayMs, Trigger.coffee),
    ];
    final storm = newStorm(before, week);
    expect(storm.trigger, Trigger.stress);
    expect(storm.strength, 4);

    int hits(List<CravingEvent> e) => stormHits(
      weekStart: week,
      trigger: Trigger.stress,
      events: e,
      plans: const [],
    );
    final coped = [craving(noon, Trigger.stress)];
    expect(hits(coped), 1);
    expect(hits([...coped, craving(noon, Trigger.stress, slip: true)]), 1);
    expect(hits([craving(noon, Trigger.coffee)]), 0);
  });

  test('a tool is recommended only after five uses that helped', () {
    ToolUse use(SosTool t, Outcome o) =>
        ToolUse(tool: t, at: noon, seconds: 60, outcome: o);
    final four = List.filled(4, use(SosTool.move, Outcome.passed));
    expect(toolOrder(four).first, SosTool.breathe);
    expect(
      toolOrder([...four, use(SosTool.move, Outcome.weaker)]).first,
      SosTool.move,
    );
    final useless = List.filled(6, use(SosTool.call, Outcome.strong));
    expect(toolOrder(useless).first, SosTool.breathe);
  });
}
