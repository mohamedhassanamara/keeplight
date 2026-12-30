import 'dart:math' as math;

import 'time.dart';

/// The times of the recovery milestones. The words are in
/// `assets/content/<language>/milestones.json`, the sources in
/// docs/next/HEALTH_SOURCES.md. The ids are stored with selfies: never rename.
enum Milestone {
  m20(20 * minuteMs),
  h8(8 * hourMs),
  h48(48 * hourMs),
  h72(72 * hourMs),
  w2(2 * weekMs),
  mo1(monthMs),
  w12(12 * weekMs),
  mo9(9 * monthMs),
  y1(yearMs),
  y5(5 * yearMs),
  y10(10 * yearMs),
  y15(15 * yearMs);

  const Milestone(this.offsetMs);
  final int offsetMs;

  static Milestone? fromId(String? id) =>
      values.where((m) => m.name == id).firstOrNull;
}

/// The next milestone that was not earned before. [runMs] is the time since
/// the last cigarette: the body's clock, not the user's score.
class NextMilestone {
  const NextMilestone(this.milestone, this.runMs);
  final Milestone milestone;
  final int runMs;

  int get remainingMs => math.max(0, milestone.offsetMs - runMs);
  double get fraction => (runMs / milestone.offsetMs).clamp(0, 1).toDouble();
}

NextMilestone? nextMilestone(Set<Milestone> earned, int runMs) {
  for (final m in Milestone.values) {
    if (!earned.contains(m)) return NextMilestone(m, runMs);
  }
  return null;
}

/// Milestones the clock has reached and that are not in [earned] yet.
List<Milestone> newlyReached(Set<Milestone> earned, int runMs) => [
  for (final m in Milestone.values)
    if (m.offsetMs <= runMs && !earned.contains(m)) m,
];
