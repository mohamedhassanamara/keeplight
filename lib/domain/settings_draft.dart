import 'format.dart';
import 'types.dart';

const currencies = ['EUR', 'TND', 'USD', 'GBP', 'AED', 'QAR'];

bool isCurrency(String value) => currencies.contains(value);

/// What the form edits. priceText stays a string so the user can type "9,".
class SettingsDraft {
  const SettingsDraft({
    required this.cigsPerDay,
    required this.cigsPerPack,
    required this.priceText,
    required this.currency,
    required this.quitAt,
    required this.dangerWindows,
  });

  final int cigsPerDay;
  final int cigsPerPack;
  final String priceText;
  final String currency;
  final int quitAt;
  final List<DangerWindow> dangerWindows;

  SettingsDraft copyWith({
    int? cigsPerDay,
    int? cigsPerPack,
    String? priceText,
    String? currency,
    int? quitAt,
    List<DangerWindow>? dangerWindows,
  }) => SettingsDraft(
    cigsPerDay: cigsPerDay ?? this.cigsPerDay,
    cigsPerPack: cigsPerPack ?? this.cigsPerPack,
    priceText: priceText ?? this.priceText,
    currency: currency ?? this.currency,
    quitAt: quitAt ?? this.quitAt,
    dangerWindows: dangerWindows ?? this.dangerWindows,
  );

  @override
  bool operator ==(Object other) =>
      other is SettingsDraft &&
      other.cigsPerDay == cigsPerDay &&
      other.cigsPerPack == cigsPerPack &&
      other.priceText == priceText &&
      other.currency == currency &&
      other.quitAt == quitAt &&
      _sameWindows(other.dangerWindows, dangerWindows);

  @override
  int get hashCode => Object.hash(
    cigsPerDay,
    cigsPerPack,
    priceText,
    currency,
    quitAt,
    Object.hashAll(dangerWindows),
  );
}

bool _sameWindows(List<DangerWindow> a, List<DangerWindow> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _priceToText(double price) {
  if (price <= 0) return '';
  return price == price.roundToDouble()
      ? price.toInt().toString()
      : price.toString();
}

SettingsDraft draftFromSettings(Settings s) => SettingsDraft(
  cigsPerDay: s.cigsPerDay.round(),
  cigsPerPack: s.cigsPerPack,
  priceText: _priceToText(s.packPrice),
  currency: isCurrency(s.currency) ? s.currency : 'EUR',
  quitAt: s.quitAt,
  dangerWindows: s.dangerWindows,
);

/// Returns a human-readable problem, or null when the draft is valid.
String? validateDraft(SettingsDraft d) {
  final price = parseDecimal(d.priceText);
  if (price == null || price <= 0) {
    return 'Enter the price of one pack, for example 9.50.';
  }
  if (price > 1000) {
    return 'That pack price looks too high. Check the decimal separator.';
  }
  if (d.cigsPerDay < 1) return 'Cigarettes per day must be at least 1.';
  if (d.cigsPerPack < 1) return 'Cigarettes per pack must be at least 1.';
  return null;
}

Settings applyDraft(Settings base, SettingsDraft d) => base.copyWith(
  cigsPerDay: d.cigsPerDay.toDouble(),
  cigsPerPack: d.cigsPerPack,
  packPrice: parseDecimal(d.priceText) ?? 0,
  currency: d.currency,
  quitAt: d.quitAt,
  dangerWindows: d.dangerWindows,
);

DangerWindow shiftWindow(DangerWindow w, int deltaMinutes) {
  final total =
      (((w.hour * 60 + w.minute + deltaMinutes) % 1440) + 1440) % 1440;
  return w.copyWith(hour: total ~/ 60, minute: total % 60);
}
