import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../content/content.dart';
import '../content/labels.dart';
import '../domain/game.dart';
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

  static DemoProfile? get _profile =>
      DemoProfile.values.where((d) => d.id == _order['profile']).firstOrNull;

  /// A made-up user is shown.
  static bool get active => _profile != null;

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

  /// Reads the control file, before the first frame.
  static Future<void> start() => _read();

  /// For a demo: points storage at its own place and fills it afresh.
  static Future<bool> prepare() async {
    final profile = _profile;
    if (!kDebugMode || profile == null) return false;
    Notifications.muted = true;
    database.dbName = 'demo_${profile.id}.db';
    await Media.init(subfolder: 'demo_${profile.id}');
    await deleteDatabase(p.join(await getDatabasesPath(), database.dbName));
    await _seed(profile);
    return true;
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
        onboarded: _order['fresh'] != true,
        remindersEnabled: true,
      ),
    );
    await repo.saveQuit(QuitSpan(start: quit.millisecondsSinceEpoch));
    await repo.savePref('v3', '1');
    await _people(profile, quit, nowMs);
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
              19 ||
              20 => random.nextBool() ? Trigger.afterMeal : Trigger.stress,
              _ => random.nextBool() ? Trigger.alcohol : Trigger.boredom,
            },
            source: random.nextDouble() < .6
                ? EventSource.sos
                : EventSource.manual,
            // Some are left unrated, as real people do.
            intensity: random.nextDouble() < .75
                ? (4.6 - 2.2 * age + random.nextDouble()).round().clamp(1, 5)
                : null,
            place: random.nextDouble() < .7
                ? switch (hour) {
                    10 || 13 || 14 || 16 => Place.work,
                    21 || 22 => random.nextBool() ? Place.friends : Place.home,
                    _ => Place.home,
                  }
                : null,
            outcome: random.nextDouble() < .7 ? Outcome.passed : Outcome.weaker,
          ),
        );
      }
    }
    for (final (day, hour, trigger, note) in [
      if (profile.days == 30) (9, 21, Trigger.alcohol, 'Terrace with Sami.'),
      if (profile.days == 30) (19, 13, Trigger.stress, null),
      if (profile.days >= 90) (12, 21, Trigger.alcohol, null),
      // Two more in a short time: what a hard week looks like.
      if (_order['hard'] == true)
        for (final back in [3, 2, 2, 1])
          (profile.days - back, 20, Trigger.stress, null),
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
    await repo.insertToolUses([
      for (final (i, e)
          in events.where((e) => e.source == EventSource.sos).indexed)
        ToolUse(
          tool: const [
            SosTool.breathe,
            SosTool.focus,
            SosTool.breathe,
            SosTool.notice,
            SosTool.move,
            SosTool.breathe,
            SosTool.reasons,
          ][i % 7],
          at: e.at,
          seconds: 90 + random.nextInt(90),
          outcome: i % 7 == 2 || i % 9 == 4 ? Outcome.strong : Outcome.passed,
        ),
    ]);
    int at(int day, int hour) => DateTime(
      quit.year,
      quit.month,
      quit.day + day,
      hour,
      12,
    ).millisecondsSinceEpoch;
    // Lessons, their actions and check-ins, most days but not all.
    for (final (i, l) in Content.lessons.indexed) {
      final t = at(i + i ~/ 6, 9);
      if (t >= nowMs - 14 * hourMs) break;
      await repo.insertEarned('lesson', l.id, t);
      await _pay(XpSource.lesson, l.id, t);
      if (i % 3 != 2) {
        await repo.insertEarned('action', l.id, t);
        await _pay(XpSource.action, l.id, t);
      }
    }
    final checks = <int>[];
    for (var d = 0; d < profile.days; d++) {
      if (random.nextDouble() > .7) continue;
      final t = at(d, 20);
      checks.add(t);
      await repo.insertCheckIn(
        CheckIn(
          at: t,
          mood: 2 + random.nextInt(3) + (d > 20 ? 1 : 0),
          urge: math.max(0, 3 - d ~/ 12 - random.nextInt(2)),
        ),
      );
      await _pay(XpSource.checkIn, 'd$d', t);
    }
    final have = <Returned>{};
    for (var d = 0; d <= profile.days; d++) {
      final t = math.min(at(d, 22), nowMs);
      final fresh = newlyReturned(
        have,
        CoastCounts(
          days: d,
          lanterns: events.where((e) => !e.isSlip && e.at <= t).length,
          lessons: math.min(d * 6 ~/ 7, Content.lessons.length),
          checkIns: checks.where((c) => c <= t).length,
        ),
      );
      for (final r in fresh) {
        have.add(r);
        await repo.insertEarned('returned', r.name, t);
      }
    }
    final perDay = <int, int>{};
    for (final e in events) {
      final day = startOfLocalDay(e.at);
      if ((perDay[day] ?? 0) >= 3) continue;
      perDay[day] = (perDay[day] ?? 0) + 1;
      await _pay(
        e.isSlip ? XpSource.slip : XpSource.craving,
        'demo${e.at}',
        e.at,
      );
    }
  }

  static Future<void> _pay(XpSource s, String ref, int at) => repo.insertLedger(
    LedgerEntry(
      at: at,
      source: s.name,
      ref: ref,
      xp: s.xp,
      coins: coinsFor(s.xp),
    ),
  );

  /// Reasons, plans, a contact and drawn stand-ins for photos.
  static Future<void> _people(DemoProfile p, DateTime quit, int now) async {
    if (p == DemoProfile.before) return;
    for (final (i, words) in const [
      'Lina asking me to come and play, and me saying yes.',
      'The fourth floor without stopping.',
    ].indexed) {
      await repo.insertReason(
        Reason(kind: ReasonKind.text, body: words, createdAt: now - i),
      );
    }
    for (final (t, then) in const [
      (Trigger.coffee, 'drink it standing at the window'),
      (Trigger.afterMeal, 'get up and brush my teeth'),
    ]) {
      await repo.savePlan(
        IfThenPlan(
          trigger: t,
          ifText: t.ifText,
          thenText: then,
          updatedAt: quit.millisecondsSinceEpoch,
        ),
      );
    }
    await repo.savePref('contact.name', 'Sami');
    await repo.savePref('contact.phone', '+33 6 00 00 00 00');
    if (p.days < 30) return;
    for (final (i, m) in ['m20', 'mo1'].indexed) {
      final path = 'selfies/demo-$m.png';
      final file = Media.resolve(path)..parent.createSync(recursive: true);
      file.writeAsBytesSync(await _drawnFace(i));
      await repo.upsertSelfie(
        MilestoneSelfie(
          milestoneId: m,
          path: path,
          takenAt: quit.millisecondsSinceEpoch + i * 30 * dayMs + hourMs,
        ),
      );
    }
  }

  static Future<Uint8List> _drawnFace(int i) async {
    final r = ui.PictureRecorder();
    final c = ui.Canvas(r);
    ui.Paint fill(int v) => ui.Paint()..color = ui.Color(v);
    c
      ..drawRect(
        const ui.Rect.fromLTWH(0, 0, 600, 800),
        fill(i == 0 ? 0xFF6F8794 : 0xFFE3B98A),
      )
      ..drawOval(const ui.Rect.fromLTWH(90, 620, 420, 400), fill(0xFF3C6E78))
      ..drawOval(const ui.Rect.fromLTWH(150, 160, 300, 400), fill(0xFFC98F6B))
      ..drawOval(const ui.Rect.fromLTWH(140, 120, 320, 180), fill(0xFF3A2A22))
      ..drawCircle(const ui.Offset(240, 360), 14, fill(0xFF2A1E18))
      ..drawCircle(const ui.Offset(360, 360), 14, fill(0xFF2A1E18));
    final image = await r.endRecording().toImage(600, 800);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  }
}
