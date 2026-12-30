import 'dart:convert';
import 'dart:ui' show Locale, TextDirection;

import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// Localisation: the English sentence is the key and `assets/l10n/<code>.json`
/// maps it to a translation. `dart run tool/l10n.dart` collects the keys.
///
/// To add a language: add its JSON file, its folder in `assets/content/`, and
/// its code to [supported].
abstract final class L10n {
  static const supported = ['en'];

  static String code = 'en';
  static Map<String, String> _table = const {};

  /// The phone shows 21:00 and not 9:00 PM.
  static bool hours24 = false;

  /// Debug only: long text, or right to left, to check that layouts hold.
  static bool stretch = false;
  static bool forceRtl = false;

  static Locale get locale => Locale(code);

  static TextDirection get direction => forceRtl || Bidi.isRtlLanguage(code)
      ? TextDirection.rtl
      : TextDirection.ltr;

  static Future<void> load(Iterable<Locale> wanted) async {
    code =
        wanted
            .map((l) => l.languageCode)
            .where(supported.contains)
            .firstOrNull ??
        'en';
    Intl.defaultLocale = code;
    await initializeDateFormatting(code);
    if (code == 'en') return; // the keys are the English text
    final raw = await rootBundle.loadString('assets/l10n/$code.json');
    _table = (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();
  }

  /// Loads `assets/content/<language>/<name>.json`.
  static Future<dynamic> content(String name) async => jsonDecode(
    await rootBundle.loadString('assets/content/$code/$name.json'),
  );

  static String lookup(String key) {
    final text = _table[key] ?? key;
    return stretch ? '$text ${'~' * (text.length * .35).ceil()}' : text;
  }
}

String fill(String text, Map<String, Object> args) {
  for (final e in args.entries) {
    text = text.replaceAll('{${e.key}}', '${e.value}');
  }
  return text;
}

/// Translates [text] and fills `{name}` placeholders.
String tr(String text, [Map<String, Object> args = const {}]) =>
    fill(L10n.lookup(text), args);

/// Translates a text with a count in it. Languages with more forms than two
/// (Arabic has six) add keys such as "{n} days@few" to their file.
String trn(
  int n,
  String one,
  String other, [
  Map<String, Object> args = const {},
]) {
  final form = Intl.pluralLogic<String>(
    n,
    locale: L10n.code,
    zero: '$other@zero',
    one: one,
    two: '$other@two',
    few: '$other@few',
    many: '$other@many',
    other: other,
  );
  final key = L10n._table.containsKey(form) || form == one ? form : other;
  return fill(L10n.lookup(key), {
    'n': NumberFormat.decimalPattern(L10n.code).format(n),
    ...args,
  });
}
