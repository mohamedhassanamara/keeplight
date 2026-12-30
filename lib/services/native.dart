import 'dart:convert';

import 'package:flutter/services.dart';

import '../debug/demo.dart';

/// What Flutter cannot do itself: ios/Runner/NativeBridge.swift and
/// MainActivity.kt. Every call is safe where the other side is missing.
abstract final class Native {
  static const _channel = MethodChannel('keeplight/native');

  /// Where a widget, tile or shortcut wants to go. Asked once per launch.
  static Future<String?> launch() => _try('launch');

  static void onOpen(void Function(String place) open) {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'open') return;
      final place = await launch();
      if (place != null) open(place);
    });
  }

  /// The system's contact picker: needs no access to the address book.
  static Future<({String name, String phone})?> pickContact() async {
    final r = await _try<Map<Object?, Object?>>('pickContact');
    final phone = r?['phone'] as String?;
    if (phone == null || phone.isEmpty) return null;
    return (name: r?['name'] as String? ?? '', phone: phone);
  }

  static Future<void> widget({
    required int days,
    required int lanterns,
    required int quitAt,
    required double clear,
  }) async {
    if (Demo.active) return;
    await _try<bool>('widget', {
      'json': jsonEncode({
        'days': days,
        'lanterns': lanterns,
        'quitAt': quitAt,
        'clear': clear,
      }),
    });
  }

  static Future<T?> _try<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
