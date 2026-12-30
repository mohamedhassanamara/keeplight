import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/types.dart';
import 'database.dart';

/// The only code allowed to write SQL.

List<DangerWindow> _parseWindows(String json) {
  try {
    final value = jsonDecode(json);
    if (value is List) {
      return value
          .map((e) => DangerWindow.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  } catch (_) {
    // fall through to defaults
  }
  return defaultDangerWindows;
}

Settings _rowToSettings(Map<String, Object?> row) => Settings(
  cigsPerDay: (row['cigs_per_day'] as num).toDouble(),
  packPrice: (row['pack_price'] as num).toDouble(),
  cigsPerPack: (row['cigs_per_pack'] as num).toInt(),
  currency: row['currency'] as String,
  quitAt: (row['quit_at'] as num).toInt(),
  dangerWindows: _parseWindows(row['danger_windows'] as String),
  voiceNotePath: row['voice_note_uri'] as String?,
  onboarded: row['onboarded'] == 1,
  remindersEnabled: row['reminders_enabled'] == 1,
);

CravingEvent _rowToEvent(Map<String, Object?> row) => CravingEvent(
  id: row['id'] as int,
  type: row['type'] == 'slip' ? EventType.slip : EventType.resisted,
  at: (row['at'] as num).toInt(),
  cigarettes: (row['cigarettes'] as num).toInt(),
  trigger: Trigger.fromId(row['trigger_kind'] as String?),
  missing: Countermeasure.fromId(row['missing_countermeasure'] as String?),
  source: row['source'] == 'sos' ? EventSource.sos : EventSource.manual,
  note: row['note'] as String?,
);

Map<String, Object?> _eventToRow(CravingEvent e) => {
  'type': e.type.name,
  'at': e.at,
  'cigarettes': e.cigarettes,
  'trigger_kind': e.trigger?.id,
  'missing_countermeasure': e.missing?.id,
  'source': e.source.name,
  'note': e.note,
};

// ---------- settings ----------

Future<Settings?> loadSettings() async {
  final db = await getDb();
  final rows = await db.query('settings', where: 'id = 1');
  return rows.isEmpty ? null : _rowToSettings(rows.first);
}

Future<void> saveSettings(Settings s) async {
  final db = await getDb();
  await db.rawInsert(
    '''INSERT INTO settings
         (id, cigs_per_day, pack_price, cigs_per_pack, currency, quit_at, danger_windows,
          voice_note_uri, onboarded, reminders_enabled)
       VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT (id) DO UPDATE SET
         cigs_per_day = excluded.cigs_per_day,
         pack_price = excluded.pack_price,
         cigs_per_pack = excluded.cigs_per_pack,
         currency = excluded.currency,
         quit_at = excluded.quit_at,
         danger_windows = excluded.danger_windows,
         voice_note_uri = excluded.voice_note_uri,
         onboarded = excluded.onboarded,
         reminders_enabled = excluded.reminders_enabled''',
    [
      s.cigsPerDay,
      s.packPrice,
      s.cigsPerPack,
      s.currency,
      s.quitAt,
      jsonEncode(s.dangerWindows.map((w) => w.toJson()).toList()),
      s.voiceNotePath,
      s.onboarded ? 1 : 0,
      s.remindersEnabled ? 1 : 0,
    ],
  );
}

// ---------- events ----------

Future<int> insertEvent(CravingEvent event) async {
  final db = await getDb();
  return db.insert('events', _eventToRow(event));
}

/// One transaction for hundreds of inserts: fast and all-or-nothing.
Future<void> insertEvents(List<CravingEvent> events) async {
  final db = await getDb();
  await db.transaction((txn) async {
    final batch = txn.batch();
    for (final e in events) {
      batch.insert('events', _eventToRow(e));
    }
    await batch.commit(noResult: true);
  });
}

Future<List<CravingEvent>> listEvents([int sinceMs = 0]) async {
  final db = await getDb();
  final rows = await db.query(
    'events',
    where: 'at >= ?',
    whereArgs: [sinceMs],
    orderBy: 'at DESC',
  );
  return rows.map(_rowToEvent).toList();
}

Future<void> deleteEvent(int id) async {
  final db = await getDb();
  await db.delete('events', where: 'id = ?', whereArgs: [id]);
}

// ---------- selfies ----------

Future<void> upsertSelfie(MilestoneSelfie selfie) async {
  final db = await getDb();
  await db.insert('milestone_selfies', {
    'milestone_id': selfie.milestoneId,
    'uri': selfie.path,
    'taken_at': selfie.takenAt,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<List<MilestoneSelfie>> listSelfies() async {
  final db = await getDb();
  final rows = await db.query('milestone_selfies');
  return rows
      .map(
        (r) => MilestoneSelfie(
          milestoneId: r['milestone_id'] as String,
          path: r['uri'] as String,
          takenAt: (r['taken_at'] as num).toInt(),
        ),
      )
      .toList();
}

Future<void> deleteSelfie(String milestoneId) async {
  final db = await getDb();
  await db.delete(
    'milestone_selfies',
    where: 'milestone_id = ?',
    whereArgs: [milestoneId],
  );
}

// ---------- wishlist ----------

Future<List<WishItem>> listWishlist() async {
  final db = await getDb();
  final rows = await db.query('wishlist', orderBy: 'price ASC');
  return rows
      .map(
        (r) => WishItem(
          id: r['id'] as int,
          title: r['title'] as String,
          price: (r['price'] as num).toDouble(),
          createdAt: (r['created_at'] as num).toInt(),
        ),
      )
      .toList();
}

Future<WishItem> addWishItem(String title, double price) async {
  final db = await getDb();
  final createdAt = DateTime.now().millisecondsSinceEpoch;
  final id = await db.insert('wishlist', {
    'title': title,
    'price': price,
    'created_at': createdAt,
  });
  return WishItem(id: id, title: title, price: price, createdAt: createdAt);
}

Future<void> deleteWishItem(int id) async {
  final db = await getDb();
  await db.delete('wishlist', where: 'id = ?', whereArgs: [id]);
}

// ---------- danger zone ----------

Future<void> resetAllData() async {
  final db = await getDb();
  await db.transaction((txn) async {
    for (final table in [
      'events',
      'settings',
      'milestone_selfies',
      'wishlist',
    ]) {
      await txn.delete(table);
    }
  });
}
