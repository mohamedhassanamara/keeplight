import 'format.dart';

const secondMs = 1000;
const minuteMs = 60 * secondMs;
const hourMs = 60 * minuteMs;
const dayMs = 24 * hourMs;
const weekMs = 7 * dayMs;
const monthMs = 30 * dayMs; // "month" milestones use 30 days
const yearMs = 365 * dayMs;

typedef DurationParts = ({int days, int hours, int minutes, int seconds});

DurationParts splitDuration(int ms) {
  final total = ms < 0 ? 0 : ms ~/ secondMs;
  return (
    days: total ~/ 86400,
    hours: (total % 86400) ~/ 3600,
    minutes: (total % 3600) ~/ 60,
    seconds: total % 60,
  );
}

/// "3d 04:12:09" or "04:12:09"
String formatElapsed(int ms) {
  final p = splitDuration(ms);
  final clock = '${pad2(p.hours)}:${pad2(p.minutes)}:${pad2(p.seconds)}';
  return p.days > 0 ? '${p.days}d $clock' : clock;
}

/// "2d 4h", "3h 12m" or "4m 05s"
String formatCountdown(int ms) {
  final p = splitDuration(ms);
  if (p.days > 0) return '${p.days}d ${p.hours}h';
  if (p.hours > 0) return '${p.hours}h ${p.minutes}m';
  return '${p.minutes}m ${pad2(p.seconds)}s';
}

int startOfLocalDay(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
}

/// Calendar arithmetic, so days with 23 or 25 hours are still one day.
int nextLocalDay(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(d.year, d.month, d.day + 1).millisecondsSinceEpoch;
}

int startOfLocalWeek(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(
    d.year,
    d.month,
    d.day - (d.weekday - 1),
  ).millisecondsSinceEpoch;
}
