import 'dart:math' as math;

import 'game.dart';
import 'time.dart';
import 'types.dart';

/// The coast at the end of one day, for looking back.
class CoastDay {
  const CoastDay({
    required this.at,
    required this.days,
    required this.lanterns,
    required this.returned,
    required this.slip,
  });

  final int at;
  final int days;
  final int lanterns;

  /// What came back on this day.
  final List<Returned> returned;

  /// A cigarette was logged on this day.
  final bool slip;
}

/// One entry for each day from the first quit until now, in a single pass.
/// The last one is this moment, with the same numbers as on Today.
List<CoastDay> coastDays({
  required List<QuitSpan> spans,
  required List<CravingEvent> events,
  required Map<Returned, int> returnedAt,
  required int now,
  required int daysNow,
}) {
  if (spans.isEmpty) return const [];
  final first = spans.map((q) => q.start).reduce(math.min);
  if (first > now) return const [];
  final lit = [
    for (final e in events)
      if (!e.isSlip) e.at,
  ]..sort();
  final slipDays = {
    for (final e in events)
      if (e.isSlip) startOfLocalDay(e.at),
  };
  final back = returnedAt.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));

  final list = <CoastDay>[];
  var days = 0, lanterns = 0, r = 0;
  for (var d = startOfLocalDay(first); d <= now;) {
    final next = nextLocalDay(d);
    final last = next > now;
    final end = last ? now : next;
    while (lanterns < lit.length && lit[lanterns] <= end) {
      lanterns++;
    }
    final came = <Returned>[];
    while (r < back.length && (last || back[r].value < next)) {
      came.add(back[r++].key);
    }
    final covered = spans.any(
      (q) => q.start < next && (q.end == null || q.end! >= next),
    );
    if (!last && covered && !slipDays.contains(d)) days++;
    list.add(
      CoastDay(
        at: end,
        days: last ? daysNow : math.min(days, daysNow),
        lanterns: last ? lit.length : lanterns,
        returned: came,
        slip: slipDays.contains(d),
      ),
    );
    d = next;
  }
  return list;
}
