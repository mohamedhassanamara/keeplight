import 'forecast.dart';
import 'time.dart';
import 'types.dart';

/// Below this, a list of counts says more about chance than about the person.
const minForPattern = 5;

/// Counts per value, most frequent first; events without the value are left
/// out and counted in [unknown].
({List<(T, int)> counts, int unknown}) countBy<T extends Enum>(
  List<CravingEvent> events,
  T? Function(CravingEvent) of,
) {
  final m = <T, int>{};
  var unknown = 0;
  for (final e in events) {
    final v = of(e);
    v == null ? unknown++ : m[v] = (m[v] ?? 0) + 1;
  }
  final list = [for (final e in m.entries) (e.key, e.value)]
    ..sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$1.index - b.$1.index);
  return (counts: list, unknown: unknown);
}

/// Cravings in each of the 24 hours.
List<int> perHour(List<CravingEvent> events) {
  final h = List.filled(24, 0);
  for (final e in events) {
    h[DateTime.fromMillisecondsSinceEpoch(e.at).hour]++;
  }
  return h;
}

class DayStrength {
  const DayStrength(this.day, this.count, this.average);
  final int day;
  final int count;

  /// Null when nothing was rated that day: a gap, not a zero.
  final double? average;
}

/// The last [days] days, oldest first.
List<DayStrength> strengthByDay(List<CravingEvent> events, int now, int days) {
  final keys = <int>[];
  var d = startOfLocalDay(now);
  for (var i = 0; i < days; i++) {
    keys.insert(0, d);
    d = startOfLocalDay(d - 1);
  }
  final by = <int, List<CravingEvent>>{for (final k in keys) k: []};
  for (final e in events) {
    by[startOfLocalDay(e.at)]?.add(e);
  }
  return [
    for (final k in keys)
      () {
        final rated = [for (final e in by[k]!) ?e.intensity];
        return DayStrength(
          k,
          by[k]!.length,
          rated.isEmpty ? null : rated.reduce((a, b) => a + b) / rated.length,
        );
      }(),
  ];
}

/// One week looked back on, and the one thing to plan for the next.
class WeekStory {
  const WeekStory({
    required this.start,
    required this.ridden,
    required this.slips,
    required this.before,
    required this.top,
    required this.quietest,
    required this.risk,
  });
  final int start;
  final int ridden;
  final int slips;

  /// All cravings of the week before, or null if there is no such week yet.
  final int? before;

  /// The trigger most of them had, if at least three did.
  final Trigger? top;

  /// The day (epoch ms) with no craving logged, if others had some.
  final int? quietest;
  final RiskWindow? risk;

  int get all => ridden + slips;
}

WeekStory weekStory(
  List<CravingEvent> events,
  int now,
  Forecast forecast, {
  int back = 0,
}) {
  var start = startOfLocalWeek(now);
  for (var i = 0; i < back; i++) {
    start = startOfLocalWeek(start - 1);
  }
  final end = nextLocalDay(start + 6 * dayMs + 2 * hourMs);
  final previous = startOfLocalWeek(start - 1);
  final mine = events.where((e) => e.at >= start && e.at < end).toList();
  final first = events.isEmpty ? now : events.last.at;
  final counts = countBy(mine, (e) => e.trigger).counts;
  int? quiet;
  for (var d = start; d < end && d <= now; d = nextLocalDay(d)) {
    final next = nextLocalDay(d);
    if (!mine.any((e) => e.at >= d && e.at < next)) quiet = d;
  }
  return WeekStory(
    start: start,
    ridden: mine.where((e) => !e.isSlip).length,
    slips: mine.where((e) => e.isSlip).length,
    before: first > previous + dayMs
        ? null
        : events.where((e) => e.at >= previous && e.at < start).length,
    top: counts.isNotEmpty && counts.first.$2 >= 3 ? counts.first.$1 : null,
    quietest: mine.length >= 3 ? quiet : null,
    risk: forecast.windows.fold<RiskWindow?>(
      null,
      (a, b) => a == null || b.hits > a.hits ? b : a,
    ),
  );
}
