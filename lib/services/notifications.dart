import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminders.dart';
import '../domain/types.dart';

const dangerChannelId = 'danger-windows';
const _payloadPrefix = 'danger:';
const sosPayload = 'sos';
const _baseId = 1000;

typedef NotificationTapHandler = void Function(String? payload);

abstract final class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Demo profiles must never touch the real reminders.
  static bool muted = false;
  static NotificationTapHandler? onTap;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      dangerChannelId,
      'Danger window reminders',
      channelDescription:
          'A heads-up 10 minutes before the times you usually smoke.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      color: Color(0xFF5EEAD4),
      playSound: false,
    ),
    iOS: DarwinNotificationDetails(
      presentSound: false,
      presentBadge: false,
      presentBanner: true,
      presentList: true,
    ),
  );

  /// Sets up time zones and tap handling. Returns the payload of the
  /// notification that launched the app, if any.
  static Future<String?> init() async {
    if (_initialized || muted) return null;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Fall back to UTC; reminders would then be off by the UTC offset.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permissions are asked only when the user turns reminders on.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onTap?.call(response.payload),
    );
    _initialized = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false)
        ? launch!.notificationResponse?.payload
        : null;
  }

  static bool isSosPayload(String? payload) =>
      payload != null &&
      (payload == sosPayload || payload.startsWith(_payloadPrefix));

  /// Returns (granted, canAskAgain).
  static Future<({bool granted, bool canAskAgain})> requestPermission() async {
    var status = await Permission.notification.status;
    if (status.isGranted) return (granted: true, canAskAgain: true);
    status = await Permission.notification.request();
    return (
      granted: status.isGranted,
      canAskAgain: !status.isPermanentlyDenied,
    );
  }

  static Future<void> cancelDangerWindowReminders() async {
    if (muted) return;
    final pending = await _plugin.pendingNotificationRequests();
    for (final n in pending) {
      if (n.payload?.startsWith(_payloadPrefix) ?? false) {
        await _plugin.cancel(id: n.id);
      }
    }
  }

  static tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }

  /// Cancel ours, then schedule the current set. Safe to call any number of times.
  static Future<int> syncDangerWindowReminders(
    List<DangerWindow> windows,
    bool enabled,
  ) async {
    if (!_initialized) return 0;
    await cancelDangerWindowReminders();
    if (!enabled) return 0;
    if (!await Permission.notification.isGranted) return 0;

    var count = 0;
    for (var i = 0; i < windows.length; i++) {
      final window = windows[i];
      if (!window.enabled) continue;
      final t = reminderTime(window);
      await _plugin.zonedSchedule(
        id: _baseId + i,
        title: '${window.label} in $reminderLeadMinutes minutes',
        body:
            'A craving wave may rise soon. Tap to open a 3-minute SOS session.',
        scheduledDate: _nextInstanceOf(t.hour, t.minute),
        notificationDetails: _details,
        // Inexact is fine for a heads-up and needs no exact-alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time, // repeat daily
        payload: '$_payloadPrefix${window.id}',
      );
      count++;
    }
    return count;
  }

  /// Development helper: fires once after 5 seconds.
  static Future<void> sendTestReminder() async {
    await _plugin.zonedSchedule(
      id: 999,
      title: 'Test reminder',
      body: 'Tap to open SOS.',
      scheduledDate: tz.TZDateTime.now(tz.local)
          .add(const Duration(seconds: 5)),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: sosPayload,
    );
  }
}
