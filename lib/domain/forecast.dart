import 'dart:math' as math;

import 'time.dart';
import 'types.dart';

const forecastMinCravings = 10;
const forecastMinDays = 7;
const _lookBackDays = 28;

/// The two hours of the day a craving is most likely in, and the evidence.
class RiskWindow {
  const RiskWindow({
    required this.hour,
    required this.hits,
    required this.of,
    required this.strongOnly,
    this.trigger,
  });

  /// Starts at this hour and lasts two.
  final int hour;

  /// [hits] of the last [of] cravings (or strong cravings) were in it.
  final int hits;
  final int of;
  final bool strongOnly;

  /// What most of them had in common, if most had something in common.
  final Trigger? trigger;

  bool contains(DateTime t) => t.hour == hour || t.hour == (hour + 1) % 24;
}

class Forecast {
  const Forecast({
    required this.windows,
    required this.missingCravings,
    required this.missingDays,
  });
  final List<RiskWindow> windows;

  /// What is still needed before a forecast is honest.
  final int missingCravings;
  final int missingDays;

  bool get ready => missingCravings == 0 && missingDays == 0;
}

/// Finds the risky hours with rules a person can check by counting:
/// a two-hour window needs at least 4 cravings, a quarter of all of them, and
/// twice what an even spread over a 16-hour day would give.
Forecast makeForecast(List<CravingEvent> events, int now) {
  final recent =
      events
          .where((e) => e.at <= now && e.at > now - _lookBackDays * dayMs)
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));
  final first = recent.isEmpty ? now : recent.last.at;
  final seenDays = ((startOfLocalDay(now) - startOfLocalDay(first)) / dayMs)
      .round();
  final missingCravings = math.max(0, forecastMinCravings - recent.length);
  final missingDays = math.max(0, forecastMinDays - seenDays);
  if (missingCravings > 0 || missingDays > 0) {
    return Forecast(
      windows: const [],
      missingCravings: missingCravings,
      missingDays: missingDays,
    );
  }

  int hourOf(CravingEvent e) => DateTime.fromMillisecondsSinceEpoch(e.at).hour;
  final perHour = List.filled(24, 0);
  for (final e in recent) {
    perHour[hourOf(e)]++;
  }
  final even = recent.length * 2 / 16;
  final candidates = [
    for (var h = 0; h < 24; h++) (h, perHour[h] + perHour[(h + 1) % 24]),
  ]..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));

  final windows = <RiskWindow>[];
  final used = <int>{};
  for (final (h, n) in candidates) {
    if (windows.length == 3) break;
    if (n < 4 || n < recent.length / 4 || n < even * 2) break;
    if (used.contains(h) || used.contains((h + 1) % 24)) continue;
    used.addAll([h, (h + 1) % 24]);
    windows.add(_explain(h, recent, hourOf));
  }
  windows.sort((a, b) => a.hour.compareTo(b.hour));
  return Forecast(windows: windows, missingCravings: 0, missingDays: 0);
}

RiskWindow _explain(
  int hour,
  List<CravingEvent> recent,
  int Function(CravingEvent) hourOf,
) {
  bool inside(CravingEvent e) =>
      hourOf(e) == hour || hourOf(e) == (hour + 1) % 24;
  final here = recent.where(inside).toList();
  final counts = <Trigger, int>{};
  for (final e in here) {
    final t = e.trigger;
    if (t != null && t != Trigger.other) counts[t] = (counts[t] ?? 0) + 1;
  }
  final top = counts.entries.fold<MapEntry<Trigger, int>?>(
    null,
    (best, e) => best == null || e.value > best.value ? e : best,
  );
  final common = top != null && top.value * 2 > here.length ? top.key : null;

  // Prefer the shorter, stronger sentence when it is true.
  final strong = recent
      .where((e) => e.isSlip || (e.intensity ?? 0) >= 4)
      .take(6)
      .toList();
  final strongHere = strong.where(inside).length;
  if (strong.length == 6 && strongHere >= 3) {
    return RiskWindow(
      hour: hour,
      hits: strongHere,
      of: 6,
      strongOnly: true,
      trigger: common,
    );
  }
  return RiskWindow(
    hour: hour,
    hits: here.length,
    of: recent.length,
    strongOnly: false,
    trigger: common,
  );
}
