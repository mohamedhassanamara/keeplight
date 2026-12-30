import 'dart:math' as math;

import 'time.dart';
import 'types.dart';

class Progress {
  const Progress({
    required this.elapsedMs,
    required this.expectedCigarettes,
    required this.smokedCigarettes,
    required this.avoidedCigarettes,
    required this.moneySaved,
    required this.smokeFreePct,
    required this.resisted,
    required this.slips,
  });

  final int elapsedMs;
  final double expectedCigarettes;
  final int smokedCigarettes;
  final double avoidedCigarettes;
  final double moneySaved;
  final double smokeFreePct; // 0..100
  final int resisted;
  final int slips;

  int get cravingsFaced => resisted + slips;
}

double clampDouble(double value, double min, double max) =>
    math.min(max, math.max(min, value));

Progress computeProgress(
  Settings settings,
  List<CravingEvent> events,
  int nowMs,
) {
  final elapsedMs = math.max(0, nowMs - settings.quitAt);
  final expected = settings.cigsPerDay * elapsedMs / dayMs;

  var smoked = 0;
  var resisted = 0;
  var slips = 0;
  for (final event in events) {
    if (event.at < settings.quitAt) {
      continue; // events before the quit time don't count
    }
    if (event.type == EventType.slip) {
      slips += 1;
      smoked += event.cigarettes;
    } else {
      resisted += 1;
    }
  }

  final avoided = math.max(0.0, expected - smoked);
  final pricePerCigarette = settings.cigsPerPack > 0
      ? settings.packPrice / settings.cigsPerPack
      : 0.0;
  // The floor of one day stops a single early slip from reading 0%.
  final denominator = math.max(expected, settings.cigsPerDay);
  final pct = denominator > 0
      ? clampDouble(1 - smoked / denominator, 0, 1) * 100
      : 100.0;

  return Progress(
    elapsedMs: elapsedMs,
    expectedCigarettes: expected,
    smokedCigarettes: smoked,
    avoidedCigarettes: avoided,
    moneySaved: avoided * pricePerCigarette,
    smokeFreePct: pct,
    resisted: resisted,
    slips: slips,
  );
}

/// Rounds DOWN to one decimal so any slip shows below 100%.
String formatPercent(double pct) {
  if (pct >= 100) return '100%';
  return '${((pct * 10).floor() / 10).toStringAsFixed(1)}%';
}
