import 'settings_draft.dart';
import 'types.dart';

const reminderLeadMinutes = 10;

/// 07:30 window with a 10-minute lead → 07:20. Wraps around midnight (00:05 → 23:55).
({int hour, int minute}) reminderTime(
  DangerWindow window, [
  int leadMinutes = reminderLeadMinutes,
]) {
  final shifted = shiftWindow(window, -leadMinutes);
  return (hour: shifted.hour, minute: shifted.minute);
}
