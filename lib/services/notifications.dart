import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n.dart';

/// One notification, ready to schedule.
class Notice {
  const Notice({
    required this.at,
    required this.title,
    required this.body,
    required this.route,
  });
  final DateTime at;
  final String title;
  final String body;

  /// The page a tap opens.
  final String route;
}

abstract final class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const _baseId = 2000;

  /// Demo profiles must never touch the real reminders.
  static bool muted = false;
  static void Function(String route)? onTap;

  /// Sets up time zones and tap handling. Returns the page a notification
  /// that launched the app asks for, if any.
  static Future<String?> init() async {
    if (_initialized || muted) return null;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Falls back to UTC; reminders would then be off by the UTC offset.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_lamp'),
        // Permission is asked only when the user turns reminders on.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final route = _route(r.payload);
        if (route != null) onTap?.call(route);
      },
    );
    _initialized = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false)
        ? _route(launch!.notificationResponse?.payload)
        : null;
  }

  /// Reminders of the version before had "sos" and "danger:…".
  static String? _route(String? payload) => switch (payload) {
    null => null,
    final p when p.startsWith('/') => p,
    _ => '/sos',
  };

  static Future<bool> allowed() async =>
      muted || await Permission.notification.isGranted;

  static Future<({bool granted, bool canAskAgain})> requestPermission() async {
    final status = await Permission.notification.request();
    return (
      granted: status.isGranted,
      canAskAgain: !status.isPermanentlyDenied,
    );
  }

  /// Replaces everything that is scheduled with [notices].
  static Future<void> replaceAll(List<Notice> notices) async {
    if (muted || !_initialized) return;
    await _plugin.cancelAll();
    if (notices.isEmpty || !await Permission.notification.isGranted) return;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        tr('Reminders'),
        importance: Importance.defaultImportance,
        color: const Color(0xFFFFC55C),
        playSound: false,
        visibility: NotificationVisibility.private,
      ),
      iOS: const DarwinNotificationDetails(
        presentSound: false,
        presentBadge: false,
        presentBanner: true,
        presentList: true,
      ),
    );
    for (final (i, n) in notices.indexed) {
      await _plugin.zonedSchedule(
        id: _baseId + i,
        title: n.title,
        body: n.body,
        scheduledDate: tz.TZDateTime.from(n.at, tz.local),
        notificationDetails: details,
        // Inexact is fine here and needs no exact-alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: n.route,
      );
    }
  }
}
