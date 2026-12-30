import 'dart:math' as math;

import 'time.dart';
import 'types.dart';

/// Which part of quitting the user is in. The whole app changes with it.
enum Phase { before, first72, weeks, after }

/// Where the user stands right now. Every number a slip can touch is here.
class Standing {
  const Standing({
    required this.phase,
    required this.quitAt,
    required this.smokeFreeDays,
    required this.runStart,
    required this.runMs,
    required this.lastSlipAt,
    required this.moneySaved,
    required this.avoided,
    required this.smokingAgain,
    required this.now,
  });

  final Phase phase;
  final int quitAt;
  final int now;

  /// Finished days without a logged cigarette. Never goes down.
  final int smokeFreeDays;

  /// The current run: from the last cigarette, or from the quit time.
  final int runStart;
  final int runMs;
  final int? lastSlipAt;

  /// An estimate, never below zero.
  final double moneySaved;
  final int avoided;

  /// Cigarettes on most recent days: time to offer a new date, kindly.
  final bool smokingAgain;

  bool get started => phase != Phase.before;

  /// Days since the quit time, whatever happened since. The coast grows with
  /// [smokeFreeDays]; lessons follow this one.
  int get dayNumber => started ? (now - quitAt) ~/ dayMs : 0;
}

/// Works out the [Standing] from what was logged.
///
/// * A day counts once it is over, if the quit had started and no cigarette
///   was logged on it. [bestDays] is the highest total ever shown, so a slip
///   logged for an earlier day cannot take one away.
/// * Money is the usual spending over the quit time, minus logged cigarettes.
Standing standingAt({
  required Settings settings,
  required List<QuitSpan> spans,
  required List<CravingEvent> events,
  required int now,
  int bestDays = 0,
}) {
  final quits = [...spans]..sort((a, b) => a.start.compareTo(b.start));
  if (quits.isEmpty) quits.add(QuitSpan(start: settings.quitAt));
  final current = quits.last;

  final slips = [
    for (final e in events)
      if (e.isSlip && quits.any((q) => _within(q, e.at)) && e.at <= now) e,
  ];
  final slipDays = {for (final e in slips) startOfLocalDay(e.at)};

  // Days.
  var days = 0;
  final today = startOfLocalDay(now);
  for (var d = startOfLocalDay(quits.first.start); d < today;) {
    final next = nextLocalDay(d);
    final covered = quits.any(
      (q) => q.start < next && (q.end == null || q.end! >= next),
    );
    if (covered && !slipDays.contains(d)) days++;
    d = next;
  }

  // Money and cigarettes.
  var expected = 0.0;
  for (final q in quits) {
    final end = math.min(q.end ?? now, now);
    if (end > q.start) {
      expected += settings.cigsPerDay * (end - q.start) / dayMs;
    }
  }
  final smoked = slips.fold<int>(0, (n, e) => n + e.cigarettes);
  final avoided = math.max(0.0, expected - smoked);
  final each = settings.cigsPerPack > 0
      ? settings.packPrice / settings.cigsPerPack
      : 0.0;

  final lastSlip = slips.isEmpty
      ? null
      : slips.map((e) => e.at).reduce(math.max);
  final runStart = math.max(current.start, lastSlip ?? 0);
  final since = now - current.start;
  final recentSlipDays = slipDays
      .where((d) => d > today - 7 * dayMs - hourMs)
      .length;

  return Standing(
    phase: since < 0
        ? Phase.before
        : since < 72 * hourMs
        ? Phase.first72
        : since < 28 * dayMs
        ? Phase.weeks
        : Phase.after,
    quitAt: current.start,
    now: now,
    smokeFreeDays: math.max(days, bestDays),
    runStart: runStart,
    runMs: math.max(0, now - runStart),
    lastSlipAt: lastSlip,
    moneySaved: avoided * each,
    avoided: avoided.floor(),
    smokingAgain: since > 0 && recentSlipDays >= 4,
  );
}

/// When [offsetMs] without a cigarette was first reached: in the first run that
/// was long enough, even if a later slip started a new one.
int firstReached({
  required int quitAt,
  required Iterable<int> slips,
  required int offsetMs,
  required int now,
}) {
  final starts = [quitAt, ...slips.where((s) => s > quitAt)]..sort();
  for (final (i, start) in starts.indexed) {
    final end = i + 1 < starts.length ? starts[i + 1] : now;
    if (end - start >= offsetMs) return start + offsetMs;
  }
  return now;
}

bool _within(QuitSpan q, int at) =>
    at >= q.start && (q.end == null || at < q.end!);
