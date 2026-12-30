import 'sos.dart' show RandomSource, defaultRandom;
import 'time.dart';
import 'types.dart';

class DayBucket {
  DayBucket({required this.dayStart, required this.label});
  final int dayStart;
  final String label; // "14/11"
  int resisted = 0;
  int slips = 0;
  int get total => resisted + slips;
}

/// One bucket per local day, oldest first, ending today.
List<DayBucket> dailyCounts(List<CravingEvent> events, int days, int nowMs) {
  final today = DateTime.fromMillisecondsSinceEpoch(startOfLocalDay(nowMs));
  final buckets = <DayBucket>[
    for (var i = days - 1; i >= 0; i--)
      () {
        final d = DateTime(
          today.year,
          today.month,
          today.day - i,
        ); // DST-safe day arithmetic
        return DayBucket(
          dayStart: d.millisecondsSinceEpoch,
          label: '${d.day}/${d.month}',
        );
      }(),
  ];
  final indexByDay = {
    for (var i = 0; i < buckets.length; i++) buckets[i].dayStart: i,
  };
  for (final event in events) {
    final i = indexByDay[startOfLocalDay(event.at)];
    if (i == null) continue;
    if (event.type == EventType.slip) {
      buckets[i].slips += 1;
    } else {
      buckets[i].resisted += 1;
    }
  }
  return buckets;
}

class HourBucket {
  HourBucket(this.hour);
  final int hour; // 0-23 local time
  int resisted = 0;
  int slips = 0;
  int get total => resisted + slips;
}

List<HourBucket> hourlyHazard(List<CravingEvent> events, int sinceMs) {
  final buckets = List.generate(24, HourBucket.new);
  for (final event in events) {
    if (event.at < sinceMs) continue;
    final bucket = buckets[DateTime.fromMillisecondsSinceEpoch(event.at).hour];
    if (event.type == EventType.slip) {
      bucket.slips += 1;
    } else {
      bucket.resisted += 1;
    }
  }
  return buckets;
}

HourBucket? peakHour(List<HourBucket> buckets) {
  HourBucket? best;
  for (final b in buckets) {
    if (b.total > 0 && (best == null || b.total > best.total)) best = b;
  }
  return best;
}

class RangeSummary {
  const RangeSummary({
    required this.resisted,
    required this.slips,
    required this.perDay,
    required this.resistedShare,
  });
  final int resisted;
  final int slips;
  final double perDay;
  final double? resistedShare; // 0..1, null when nothing logged
}

RangeSummary summarize(List<DayBucket> buckets) {
  var resisted = 0;
  var slips = 0;
  for (final b in buckets) {
    resisted += b.resisted;
    slips += b.slips;
  }
  final total = resisted + slips;
  return RangeSummary(
    resisted: resisted,
    slips: slips,
    perDay: buckets.isNotEmpty ? total / buckets.length : 0,
    resistedShare: total > 0 ? resisted / total : null,
  );
}

/// Hours covered by enabled danger windows (a window covers its own hour).
Set<int> dangerHours(List<DangerWindow> windows) => {
  for (final w in windows)
    if (w.enabled) w.hour,
};

/// Development helper: realistic fake history with peaks after waking, lunch and dinner.
List<CravingEvent> makeDemoEvents(
  int nowMs,
  int days, [
  RandomSource random = defaultRandom,
]) {
  const hourWeights = [
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    4,
    5,
    3,
    2,
    2,
    3,
    6,
    3,
    2,
    2,
    2,
    3,
    4,
    6,
    4,
    3,
    1,
  ];
  final totalWeight = hourWeights.fold<int>(0, (sum, w) => sum + w);
  int pickHour() {
    var r = random() * totalWeight;
    for (var h = 0; h < 24; h++) {
      r -= hourWeights[h];
      if (r < 0) return h;
    }
    return 12;
  }

  final events = <CravingEvent>[];
  final today = DateTime.fromMillisecondsSinceEpoch(startOfLocalDay(nowMs));
  for (var d = days - 1; d >= 0; d--) {
    final day = DateTime(
      today.year,
      today.month,
      today.day - d,
    ).millisecondsSinceEpoch;
    // Older days have more cravings: ~10 per day fading to ~3.
    final count = (3 + 7 * (d / days) + random() * 2).round();
    for (var i = 0; i < count; i++) {
      final at = day + pickHour() * hourMs + (random() * 60).floor() * minuteMs;
      if (at > nowMs) continue;
      final slip = random() < 0.05;
      events.add(
        CravingEvent(
          type: slip ? EventType.slip : EventType.resisted,
          at: at,
          cigarettes: slip ? 1 : 0,
          source: random() < 0.4 ? EventSource.sos : EventSource.manual,
        ),
      );
    }
  }
  return events;
}
