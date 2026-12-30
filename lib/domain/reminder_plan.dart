import 'forecast.dart';
import 'standing.dart';
import 'time.dart';
import 'types.dart';

/// iOS keeps only the 64 notifications that fire soonest. Stay well below.
const maxPending = 50;
const _daysAhead = 10;

enum ReminderKind { milestone, quitDay, risk, checkIn, lesson, weekly }

class PlannedReminder {
  const PlannedReminder({
    required this.kind,
    required this.at,
    this.window,
    this.label,
  });
  final ReminderKind kind;
  final DateTime at;
  final RiskWindow? window;

  /// The name the user gave a time, if this one is theirs.
  final String? label;
}

class ReminderPrefs {
  const ReminderPrefs({
    this.enabled = false,
    this.perDay = 3,
    this.perDayFirst72 = 5,
    this.quietFrom = 22,
    this.quietTo = 8,
    this.checkIn = true,
    this.lesson = true,
    this.risk = true,
    this.milestones = true,
  });
  final bool enabled;
  final int perDay;
  final int perDayFirst72;

  /// Hours of the night without reminders.
  final int quietFrom;
  final int quietTo;
  final bool checkIn;
  final bool lesson;
  final bool risk;
  final bool milestones;

  bool isQuiet(DateTime t) {
    if (quietFrom == quietTo) return false;
    return quietFrom < quietTo
        ? t.hour >= quietFrom && t.hour < quietTo
        : t.hour >= quietFrom || t.hour < quietTo;
  }
}

/// Everything to schedule for the next days. The order of [ReminderKind] is
/// the order of importance: when a day is full, the last kinds are dropped.
List<PlannedReminder> planReminders({
  required ReminderPrefs prefs,
  required Standing standing,
  required Forecast forecast,
  required List<DangerWindow> ownWindows,
  required int? nextMilestoneAt,
  required DateTime now,
  bool checkedInToday = false,
  bool lessonDoneToday = false,
}) {
  if (!prefs.enabled) return const [];
  final result = <PlannedReminder>[];
  final quitAt = DateTime.fromMillisecondsSinceEpoch(standing.quitAt);

  for (var d = 0; d < _daysAhead; d++) {
    DateTime at(int hour, [int minute = 0]) =>
        DateTime(now.year, now.month, now.day + d, hour, minute);
    final dayStart = at(0), dayEnd = at(24);
    final sinceQuit = dayStart.difference(quitAt);
    final quitDay = !quitAt.isBefore(dayStart) && quitAt.isBefore(dayEnd);
    final before = !quitAt.isBefore(dayEnd);
    final early = !before && sinceQuit.inHours < 72;
    final today = <PlannedReminder>[];

    if (quitDay && quitAt.isAfter(now)) {
      today.add(PlannedReminder(kind: ReminderKind.quitDay, at: quitAt));
    }
    if (prefs.milestones && nextMilestoneAt != null) {
      final m = DateTime.fromMillisecondsSinceEpoch(nextMilestoneAt);
      if (!m.isBefore(dayStart) && m.isBefore(dayEnd)) {
        today.add(PlannedReminder(kind: ReminderKind.milestone, at: m));
      }
    }
    if (prefs.risk && !before) {
      if (forecast.windows.isNotEmpty) {
        for (final w in forecast.windows) {
          today.add(
            PlannedReminder(
              kind: ReminderKind.risk,
              at: at(w.hour).subtract(const Duration(minutes: 15)),
              window: w,
            ),
          );
        }
      } else {
        // Until there is enough data, the times the user named themselves.
        for (final w in ownWindows.where((w) => w.enabled)) {
          today.add(
            PlannedReminder(
              kind: ReminderKind.risk,
              at: at(w.hour, w.minute).subtract(const Duration(minutes: 10)),
              label: w.label,
            ),
          );
        }
      }
    }
    if (prefs.checkIn && !before && !(d == 0 && checkedInToday)) {
      today.add(PlannedReminder(kind: ReminderKind.checkIn, at: at(20, 30)));
      if (early) {
        today.add(PlannedReminder(kind: ReminderKind.checkIn, at: at(12)));
      }
    }
    if (prefs.lesson && !(d == 0 && lessonDoneToday)) {
      final late = sinceQuit.inDays >= 28;
      // After four weeks: once a week is enough.
      if (!late) {
        today.add(PlannedReminder(kind: ReminderKind.lesson, at: at(9, 30)));
      }
    }
    if (!before && dayStart.weekday == DateTime.sunday) {
      today.add(PlannedReminder(kind: ReminderKind.weekly, at: at(18)));
    }

    final usable =
        today.where((r) => r.at.isAfter(now) && !prefs.isQuiet(r.at)).toList()
          ..sort(
            (a, b) => a.kind != b.kind
                ? a.kind.index.compareTo(b.kind.index)
                : a.at.compareTo(b.at),
          );
    final limit = early || quitDay ? prefs.perDayFirst72 : prefs.perDay;
    final kept = <PlannedReminder>[];
    for (final r in usable) {
      if (kept.length == limit) break;
      // Never two within the same hour.
      if (kept.any((k) => k.at.difference(r.at).inMinutes.abs() < 60)) continue;
      kept.add(r);
    }
    result.addAll(kept);
  }
  result.sort((a, b) => a.at.compareTo(b.at));
  return result.take(maxPending).toList();
}

/// When the next milestone will be reached if nothing is smoked.
int? milestoneTime(int? offsetMs, Standing s) =>
    offsetMs == null || !s.started ? null : s.runStart + offsetMs + secondMs;
