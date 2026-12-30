import 'dart:math' as math;

import 'time.dart';

/// Builds a quit timestamp from "N days ago at HH:MM", never later than now.
int computeQuitAt(int nowMs, int daysAgo, int hour, int minute) {
  final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
  // DateTime normalizes out-of-range days, so this is DST-safe calendar arithmetic.
  final d = DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
  return math.min(d.millisecondsSinceEpoch, nowMs);
}

/// The inverse: splits a timestamp back into the three stepper values.
({int daysAgo, int hour, int minute}) splitQuitAt(int quitAt, int nowMs) {
  final q = DateTime.fromMillisecondsSinceEpoch(quitAt);
  // round() absorbs 23h/25h days around daylight-saving changes.
  final days = ((startOfLocalDay(nowMs) - startOfLocalDay(quitAt)) / dayMs)
      .round();
  return (
    daysAgo: math.max(0, days),
    hour: q.hour,
    minute: q.minute - (q.minute % 5),
  );
}
