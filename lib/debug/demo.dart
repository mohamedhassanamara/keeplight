import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../db/database.dart' as database;
import '../db/repository.dart' as repo;
import '../domain/time.dart';
import '../domain/types.dart';
import '../services/media.dart';
import '../services/notifications.dart';

/// Made-up users for looking at the app at every stage. Debug builds only.
///
/// Each profile has its own database file and its own media folder, and turns
/// the notification service off, so it cannot reach real data. Start one with
/// tool/screens.sh.
enum DemoProfile {
  before('before', -5),
  day1('day1', 0),
  day3('day3', 3),
  day30('day30', 30),
  day90('day90', 90),
  day365('day365', 365);

  const DemoProfile(this.id, this.days);
  final String id;

  /// Days since the quit time; negative means it is still ahead.
  final int days;
}

abstract final class Demo {
  /// Written into the simulator's app folder by tool/screens.sh.
  static File? _control;
  static Map<String, dynamic> _order = const {};

  static Future<void> _read() async {
    if (!kDebugMode) return;
    _control ??= File(
      p.join((await getApplicationDocumentsDirectory()).path, '.demo.json'),
    );
    try {
      _order =
          jsonDecode(await _control!.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      _order = const {}; // no file: a normal start
    }
  }

  static DemoProfile? get _profile => DemoProfile.values
      .where((d) => d.id == _order['profile'])
      .firstOrNull;

  /// The route to open first.
  static String? get route => _order['route'] as String?;

  /// Anything else the script asks for, such as a theme or an hour.
  static Object? option(String name) => _order[name];

  /// Follows the control file, so screens can change without a restart.
  static void follow(void Function(String route) go) {
    if (_order.isEmpty) return;
    Timer.periodic(const Duration(milliseconds: 250), (_) async {
      final before = _order.toString();
      await _read();
      final next = route;
      if (next != null && _order.toString() != before) go(next);
    });
  }

  /// Points storage at the right place and, for a demo, fills it afresh.
  static Future<void> prepare() async {
    await _read();
    final profile = _profile;
    if (!kDebugMode || profile == null) {
      await Media.init();
      return;
    }
    Notifications.muted = true;
    database.dbName = 'demo_${profile.id}.db';
    await Media.init(subfolder: 'demo_${profile.id}');
    await deleteDatabase(p.join(await getDatabasesPath(), database.dbName));
    await _seed(profile);
  }

  static Future<void> _seed(DemoProfile profile) async {
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final quit = switch (profile) {
      DemoProfile.before => DateTime(now.year, now.month, now.day + 5, 8),
      DemoProfile.day1 => now.subtract(const Duration(hours: 9, minutes: 20)),
      _ => DateTime(now.year, now.month, now.day - profile.days, 8),
    };
    await repo.saveSettings(
      defaultSettings.copyWith(
        cigsPerDay: 14,
        packPrice: 11.5,
        currency: 'EUR',
        quitAt: quit.millisecondsSinceEpoch,
        onboarded: true,
        remindersEnabled: true,
      ),
    );
    if (profile == DemoProfile.before) return;

    final random = math.Random(profile.days + 7);
    const hours = [7, 8, 8, 10, 13, 13, 13, 14, 16, 19, 20, 20, 21, 22];
    final events = <CravingEvent>[];
    final total = math.max(1, profile.days);
    for (var d = 0; d <= profile.days; d++) {
      final age = d / total;
      final perDay = profile.days <= 3
          ? 4
          : (5 * math.exp(-3.2 * age) + random.nextDouble() * .9).round();
      for (var i = 0; i < perDay; i++) {
        final hour = hours[random.nextInt(hours.length)];
        final at = DateTime(
          quit.year,
          quit.month,
          quit.day + d,
          hour,
          random.nextInt(60),
        ).millisecondsSinceEpoch;
        if (at > nowMs - 20 * minuteMs || at < quit.millisecondsSinceEpoch) {
          continue;
        }
        events.add(
          CravingEvent(
            type: EventType.resisted,
            at: at,
            cigarettes: 0,
            trigger: switch (hour) {
              7 || 8 => Trigger.coffee,
              10 || 16 => Trigger.workBreak,
              13 || 14 => Trigger.afterMeal,
              19 || 20 =>
                random.nextBool() ? Trigger.afterMeal : Trigger.stress,
              _ => random.nextBool() ? Trigger.alcohol : Trigger.boredom,
            },
            source: random.nextDouble() < .6
                ? EventSource.sos
                : EventSource.manual,
          ),
        );
      }
    }
    for (final (day, hour, trigger, note) in [
      if (profile.days == 30) (9, 21, Trigger.alcohol, 'Terrace with Sami.'),
      if (profile.days == 30) (19, 13, Trigger.stress, null),
      if (profile.days >= 90) (12, 21, Trigger.alcohol, null),
    ]) {
      events.add(
        CravingEvent(
          type: EventType.slip,
          at: DateTime(
            quit.year,
            quit.month,
            quit.day + day,
            hour,
            40,
          ).millisecondsSinceEpoch,
          cigarettes: 1,
          trigger: trigger,
          missing: Countermeasure.nothingPlanned,
          source: EventSource.manual,
          note: note,
        ),
      );
    }
    await repo.insertEvents(events);
    await repo.addWishItem('Running shoes', 120);
    await repo.addWishItem('Weekend in Lisbon', 480);
  }
}
