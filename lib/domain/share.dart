import 'dart:math' as math;

import 'time.dart';
import 'types.dart';

/// How much of the old smoking is gone, in percent.
///
/// The plain part: cigarettes smoked, out of those the person would have
/// smoked by now. Two out of 600 is 99.6%.
///
/// The [pull]: cigarettes close together are the moment when people slide
/// back. The first [freePerWeek] in any seven days only count as they are. From
/// the next one on, each weighs more than the one before. This extra is
/// measured against four usual weeks, not the whole time, so a good year does
/// not hide a hard week. It fades over four weeks, one cigarette at a time.
class Share {
  const Share({
    required this.percent,
    required this.smoked,
    required this.expected,
    required this.pull,
    this.pullEnds,
    this.thisWeek = 0,
  });

  static const freePerWeek = 2;
  static const step = 2;
  static const heaviest = 12;
  static const fadeMs = 28 * dayMs;

  /// A hard week shows, and still leaves most of what was won.
  static const maxPull = 20.0;

  /// 0..100.
  final double percent;
  final int smoked;

  /// Cigarettes the old habit would have been by now.
  final int expected;

  /// Points taken off because cigarettes came close together.
  final double pull;

  /// When the last of that is gone; null when there is none.
  final int? pullEnds;

  /// Cigarettes in the last seven days.
  final int thisWeek;

  bool get clean => smoked == 0;

  /// In a hard time a low number helps nobody. The app offers a new date then.
  bool get helps => percent >= 50;

  /// Rounded down to one decimal, so 100 means not a single cigarette.
  double get shown => (percent * 10 + 1e-6).floor() / 10;
}

/// The extra weight of a cigarette with [before] others in the seven days
/// before it.
int extraWeight(int before) => before < Share.freePerWeek
    ? 0
    : math.min(Share.heaviest, (before - Share.freePerWeek + 2) * Share.step);

/// The [Share] at [now]. Only cigarettes inside a quit count, as with money.
Share shareAt({
  required Settings settings,
  required List<QuitSpan> spans,
  required List<CravingEvent> events,
  required int now,
}) {
  final quits = spans.isEmpty ? [QuitSpan(start: settings.quitAt)] : spans;
  var time = 0;
  for (final q in quits) {
    time += math.max(0, math.min(q.end ?? now, now) - q.start);
  }
  final slips = [
    for (final e in events)
      if (e.isSlip &&
          e.at <= now &&
          quits.any((q) => e.at >= q.start && (q.end == null || e.at < q.end!)))
        e,
  ]..sort((a, b) => a.at.compareTo(b.at));

  final perDay = settings.cigsPerDay;
  final expected = perDay * time / dayMs;
  var smoked = 0;
  var extra = 0.0;
  final week = <int>[]; // times of the cigarettes, oldest first
  var old = 0;
  int? ends;
  for (final e in slips) {
    while (old < week.length && week[old] <= e.at - weekMs) {
      old++;
    }
    final left = (1 - (now - e.at) / Share.fadeMs).clamp(0.0, 1.0);
    for (var i = 0; i < e.cigarettes; i++) {
      final weight = extraWeight(week.length - old);
      extra += weight * left;
      if (weight > 0 && left > 0) ends = e.at + Share.fadeMs;
      week.add(e.at);
      smoked++;
    }
  }
  if (perDay <= 0) {
    return Share(percent: 100, smoked: smoked, expected: 0, pull: 0);
  }
  // At least one usual day, so an early slip cannot read as nothing won.
  final plain = 100 * (1 - smoked / math.max(expected, perDay));
  final pull = math.min(Share.maxPull, 100 * extra / (perDay * 28));
  return Share(
    percent: (plain - pull).clamp(0.0, 100.0),
    smoked: smoked,
    expected: expected.round(),
    pull: pull,
    pullEnds: ends,
    thisWeek: week.where((t) => t > now - weekMs).length,
  );
}
