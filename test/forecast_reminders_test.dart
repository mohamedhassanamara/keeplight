import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/domain/forecast.dart';
import 'package:intercept/domain/reminder_plan.dart';
import 'package:intercept/domain/standing.dart';
import 'package:intercept/domain/types.dart';

final now = DateTime(2026, 6, 20, 11);

CravingEvent craving(int daysAgo, int hour, {int? intensity, Trigger? t}) =>
    CravingEvent(
      type: EventType.resisted,
      at: DateTime(
        now.year,
        now.month,
        now.day - daysAgo,
        hour,
        20,
      ).millisecondsSinceEpoch,
      cigarettes: 0,
      source: EventSource.sos,
      intensity: intensity,
      trigger: t,
    );

Standing standing(DateTime quit) => standingAt(
  settings: defaultSettings,
  spans: [QuitSpan(start: quit.millisecondsSinceEpoch)],
  events: const [],
  now: now.millisecondsSinceEpoch,
);

List<PlannedReminder> plan({
  required DateTime quit,
  ReminderPrefs prefs = const ReminderPrefs(enabled: true),
  Forecast forecast = const Forecast(
    windows: [],
    missingCravings: 1,
    missingDays: 1,
  ),
  List<DangerWindow> own = const [],
  int? milestone,
}) => planReminders(
  prefs: prefs,
  standing: standing(quit),
  forecast: forecast,
  ownWindows: own,
  nextMilestoneAt: milestone,
  now: now,
);

Map<int, int> perDay(List<PlannedReminder> r) {
  final m = <int, int>{};
  for (final x in r) {
    final d = x.at.difference(DateTime(now.year, now.month, now.day)).inDays;
    m[d] = (m[d] ?? 0) + 1;
  }
  return m;
}

void main() {
  final ms = now.millisecondsSinceEpoch;

  group('forecast', () {
    test('says what is missing until there is enough', () {
      final few = makeForecast([
        for (var i = 1; i < 7; i++) craving(i, 13),
      ], ms);
      expect(few.ready, isFalse);
      expect(few.missingCravings, 4);
      final short = makeForecast([
        for (var i = 0; i < 12; i++) craving(i % 3, 13),
      ], ms);
      expect(short.windows, isEmpty);
      expect(short.missingDays, 5);
    });

    test('finds the hours after lunch and says why', () {
      final f = makeForecast([
        for (var i = 1; i < 9; i++)
          craving(i, 13, intensity: i.isEven ? 5 : 2, t: Trigger.afterMeal),
        craving(2, 9, intensity: 4),
        craving(4, 18, intensity: 4),
        craving(6, 21),
        craving(9, 16),
      ], ms);
      expect(f.ready, isTrue);
      final w = f.windows.single;
      expect(w.contains(DateTime(2026, 1, 1, 13, 20)), isTrue);
      expect(w.trigger, Trigger.afterMeal);
      expect(w.strongOnly, isTrue);
      expect((w.hits, w.of), (4, 6));
    });

    test('never calls an even spread a pattern', () {
      final f = makeForecast([
        for (var i = 0; i < 32; i++) craving(i % 14, 7 + i % 16),
      ], ms);
      expect(f.ready, isTrue);
      expect(f.windows, isEmpty);
    });
  });

  group('reminders', () {
    final many = [
      for (var h = 9; h < 21; h++)
        DangerWindow(id: '$h', label: '$h', hour: h, minute: 0, enabled: true),
    ];

    test('off means none', () {
      expect(
        plan(quit: DateTime(2026, 6, 1), prefs: const ReminderPrefs()),
        isEmpty,
      );
    });

    test('at most 3 a day, 5 in the first 72 hours', () {
      final settled = plan(quit: DateTime(2026, 5, 1), own: many);
      expect(perDay(settled).values.every((n) => n <= 3), isTrue);
      final fresh = perDay(plan(quit: DateTime(2026, 6, 20, 8), own: many));
      expect(fresh[1], 5);
      expect(fresh[2], 5);
      expect(fresh[5], lessThanOrEqualTo(3));
    });

    test('stays far below the iOS limit of 64', () {
      final all = plan(
        quit: DateTime(2026, 6, 20, 8),
        own: many,
        prefs: const ReminderPrefs(
          enabled: true,
          perDay: 40,
          perDayFirst72: 40,
          quietFrom: 0,
          quietTo: 0,
        ),
      );
      expect(all.length, lessThanOrEqualTo(maxPending));
    });

    test('quiet at night, and never in the past', () {
      final all = plan(
        quit: DateTime(2026, 6, 1),
        own: const [
          DangerWindow(
            id: 'n',
            label: 'n',
            hour: 23,
            minute: 30,
            enabled: true,
          ),
          DangerWindow(id: 'e', label: 'e', hour: 6, minute: 0, enabled: true),
        ],
        milestone: DateTime(2026, 6, 22, 3).millisecondsSinceEpoch,
      );
      expect(all.every((r) => r.at.hour >= 8 && r.at.hour < 22), isTrue);
      expect(all.every((r) => r.at.isAfter(now)), isTrue);
    });

    test('a forecast replaces the fixed times and comes 15 minutes before', () {
      final f = Forecast(
        windows: const [RiskWindow(hour: 13, hits: 4, of: 6, strongOnly: true)],
        missingCravings: 0,
        missingDays: 0,
      );
      final risk = plan(
        quit: DateTime(2026, 5, 1),
        own: many,
        forecast: f,
      ).where((r) => r.kind == ReminderKind.risk);
      expect(risk, hasLength(10));
      expect(risk.every((r) => r.at.hour == 12 && r.at.minute == 45), isTrue);
    });
  });
}
