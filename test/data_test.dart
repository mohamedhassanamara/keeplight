import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/db/database.dart' as database;
import 'package:intercept/db/repository.dart' as repo;
import 'package:intercept/domain/types.dart';
import 'package:intercept/services/backup.dart';
import 'package:intercept/services/media.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory root;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    root = Directory.systemTemp.createTempSync('intercept');
    await databaseFactory.setDatabasesPath(p.join(root.path, 'db'));
    Directory(p.join(root.path, 'db')).createSync();
    Directory(p.join(root.path, 'tmp')).createSync();
    Media.useFolders(p.join(root.path, 'docs'), p.join(root.path, 'tmp'));
  });

  tearDown(() async {
    await database.closeDb();
    root.deleteSync(recursive: true);
  });

  void file(String relative, String content) => Media.resolve(relative)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(content);

  /// The app as it was shipped: schema 2, with a user in it.
  Future<void> oldApp({int version = 2}) async {
    final db = await openDatabase(
      await database.databaseFile(),
      version: version,
      onCreate: (db, v) => database.migrate(db, 0, v),
    );
    await db.insert('settings', {
      'id': 1,
      'cigs_per_day': 12.0,
      'pack_price': 9.5,
      'cigs_per_pack': 20,
      'currency': 'TND',
      'quit_at': 1000,
      'danger_windows':
          '[{"id":"a","label":"Tea","hour":9,"minute":5,"enabled":true}]',
      'voice_note_uri': 'voice/day-one.m4a',
      'onboarded': 1,
      if (version > 1) 'reminders_enabled': 1,
    });
    for (final (type, at) in [('resisted', 2000), ('slip', 3000)]) {
      await db.insert('events', {
        'type': type,
        'at': at,
        'cigarettes': type == 'slip' ? 2 : 0,
        'trigger_kind': 'stress',
        'source': 'sos',
        'note': 'note $at',
      });
    }
    await db.insert('milestone_selfies', {
      'milestone_id': 'h48',
      'uri': 'selfies/a.jpg',
      'taken_at': 5,
    });
    await db.insert('wishlist', {
      'title': 'Shoes',
      'price': 80.0,
      'created_at': 6,
    });
    await db.close();
    file('voice/day-one.m4a', 'voice');
    file('selfies/a.jpg', 'photo');
  }

  Future<void> expectOldUser() async {
    final s = (await repo.loadSettings())!;
    expect(s.cigsPerDay, 12);
    expect(s.currency, 'TND');
    expect(s.dangerWindows.single.label, 'Tea');
    expect(Media.resolve(s.voiceNotePath!).readAsStringSync(), 'voice');
    final events = await repo.listEvents();
    expect(events.map((e) => (e.type, e.at, e.cigarettes, e.note)), [
      (EventType.slip, 3000, 2, 'note 3000'),
      (EventType.resisted, 2000, 0, 'note 2000'),
    ]);
    expect(events.first.trigger, Trigger.stress);
    final selfie = (await repo.listSelfies()).single;
    expect(selfie.milestoneId, 'h48');
    expect(Media.resolve(selfie.path).readAsStringSync(), 'photo');
    expect((await repo.listWishlist()).single.title, 'Shoes');
    final quit = (await repo.listQuits()).single;
    expect((quit.start, quit.end), (1000, null));
  }

  for (final version in [1, 2]) {
    test('a version $version database keeps everything', () async {
      await oldApp(version: version);
      await expectOldUser();
      // And the new columns work on it.
      await repo.insertEvent(
        const CravingEvent(
          type: EventType.resisted,
          at: 9000,
          cigarettes: 0,
          source: EventSource.sos,
          intensity: 4,
          outcome: Outcome.weaker,
          place: Place.car,
        ),
      );
      final e = (await repo.listEvents()).first;
      expect((e.intensity, e.outcome, e.place), (4, Outcome.weaker, Place.car));
    });
  }

  test('a fresh install has the same schema as an upgraded one', () async {
    Future<Set<String>> schema() async {
      final db = await database.getDb();
      return {
        for (final t in repo.allTables)
          for (final c in await db.rawQuery('PRAGMA table_info($t)'))
            '$t.${c['name']}',
      };
    }

    final fresh = await schema();
    await database.closeDb();
    File(await database.databaseFile()).deleteSync();
    await oldApp();
    expect(await schema(), fresh);
    expect(fresh, contains('events.place'));
  });

  test('backup and restore bring back database, photos and audio', () async {
    await oldApp();
    await repo.savePref('contact', 'Sam');
    final zip = await Backup.export(DateTime(2026, 5, 6));
    expect(p.basename(zip.path), 'Intercept 2026-05-06.zip');

    await repo.resetAllData();
    Media.deleteDocumentFolder('voice');
    Media.deleteDocumentFolder('selfies');
    file('selfies/newer.jpg', 'other');
    expect(await repo.loadSettings(), isNull);

    await Backup.restore(zip);
    await expectOldUser();
    expect((await repo.loadPrefs())['contact'], 'Sam');
    expect(Media.exists('selfies/newer.jpg'), isFalse);
  });

  test('a bad file changes nothing', () async {
    await oldApp();
    await expectOldUser();
    final junk = File(p.join(root.path, 'x.zip'))..writeAsStringSync('hello');
    await expectLater(Backup.restore(junk), throwsA(isA<BackupException>()));
    await expectOldUser();
  });

  test('a damaged database inside a good zip changes nothing', () async {
    await oldApp();
    final zip = await Backup.export(DateTime(2026, 5, 6));
    final bytes = zip.readAsBytesSync();
    // Break the middle of the archive.
    for (var i = bytes.length ~/ 3; i < bytes.length ~/ 3 + 400; i++) {
      bytes[i] = 7;
    }
    final broken = File(p.join(root.path, 'b.zip'))..writeAsBytesSync(bytes);
    await expectLater(Backup.restore(broken), throwsA(isA<BackupException>()));
    await expectOldUser();
  });
}
