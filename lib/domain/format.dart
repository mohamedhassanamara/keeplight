String pad2(int n) => n.toString().padLeft(2, '0');

/// Accepts "9.5", "9,50", " 12 ". Returns null for empty or invalid text.
double? parseDecimal(String text) {
  final n = double.tryParse(text.trim().replaceFirst(',', '.'));
  return n != null && n.isFinite ? n : null;
}
