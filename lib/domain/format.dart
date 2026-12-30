import 'package:intl/intl.dart';

String pad2(int n) => n.toString().padLeft(2, '0');

String formatClock(int hour, int minute) => '${pad2(hour)}:${pad2(minute)}';

/// Accepts "9.5", "9,50", " 12 ". Returns null for empty or invalid text.
double? parseDecimal(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final n = double.tryParse(trimmed.replaceFirst(',', '.'));
  return (n != null && n.isFinite) ? n : null;
}

String formatMoney(double amount, String currency) {
  try {
    final format = NumberFormat.simpleCurrency(name: currency);
    format.minimumFractionDigits = 0;
    format.maximumFractionDigits = 2;
    return format.format(amount);
  } catch (_) {
    return '${amount.toStringAsFixed(2)} $currency';
  }
}

String formatDate(int ms) =>
    DateFormat.yMMMd().format(DateTime.fromMillisecondsSinceEpoch(ms));

String formatDateTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${DateFormat.yMMMd().format(d)}, ${DateFormat.Hm().format(d)}';
}

String formatTime(int ms) =>
    DateFormat.Hm().format(DateTime.fromMillisecondsSinceEpoch(ms));
