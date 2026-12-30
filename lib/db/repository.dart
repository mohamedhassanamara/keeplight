import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/game.dart';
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
  intensity: row['intensity'] as int?,
  outcome: Outcome.fromId(row['outcome'] as String?),
  place: Place.fromId(row['place'] as String?),
);

Map<String, Object?> _eventToRow(CravingEvent e) => {
  'type': e.type.name,
  'at': e.at,
  'cigarettes': e.cigarettes,
  'trigger_kind': e.trigger?.id,
  'missing_countermeasure': e.missing?.id,
  'source': e.source.name,
  'note': e.note,
  'intensity': e.intensity,
  'outcome': e.outcome?.name,
  'place': e.place?.name,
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

Future<void> updateEvent(CravingEvent event) async {
  final db = await getDb();
  await db.update(
    'events',
    _eventToRow(event),
    where: 'id = ?',
    whereArgs: [event.id],
  );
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
          reachedAt: r['reached_at'] as int?,
        ),
      )
      .toList();
}

Future<void> markWishReached(int id, int at) async {
  final db = await getDb();
  await db.update(
    'wishlist',
    {'reached_at': at},
    where: 'id = ?',
    whereArgs: [id],
  );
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

// ---------- prefs ----------

Future<Map<String, String>> loadPrefs() async {
  final rows = await (await getDb()).query('prefs');
  return {for (final r in rows) r['key'] as String: r['value'] as String};
}

Future<void> savePref(String key, String? value) async {
  final db = await getDb();
  if (value == null) {
    await db.delete('prefs', where: 'key = ?', whereArgs: [key]);
  } else {
    await db.insert('prefs', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

// ---------- quits ----------

Future<List<QuitSpan>> listQuits() async {
  final rows = await (await getDb()).query('quits', orderBy: 'start_at');
  return [
    for (final r in rows)
      QuitSpan(
        id: r['id'] as int,
        start: r['start_at'] as int,
        end: r['end_at'] as int?,
      ),
  ];
}

Future<void> saveQuit(QuitSpan q) async {
  final db = await getDb();
  final row = {'start_at': q.start, 'end_at': q.end};
  if (q.id == null) {
    await db.insert('quits', row);
  } else {
    await db.update('quits', row, where: 'id = ?', whereArgs: [q.id]);
  }
}

// ---------- plans, reasons, check-ins, tools ----------

Future<List<IfThenPlan>> listPlans() async {
  final rows = await (await getDb()).query('plans', orderBy: 'updated_at DESC');
  return [
    for (final r in rows)
      IfThenPlan(
        id: r['id'] as int,
        trigger: Trigger.fromId(r['trigger_kind'] as String) ?? Trigger.other,
        ifText: r['if_text'] as String,
        thenText: r['then_text'] as String,
        updatedAt: r['updated_at'] as int,
      ),
  ];
}

Future<void> savePlan(IfThenPlan p) async {
  final db = await getDb();
  final row = {
    'trigger_kind': p.trigger.id,
    'if_text': p.ifText,
    'then_text': p.thenText,
    'updated_at': p.updatedAt,
  };
  if (p.id == null) {
    await db.insert('plans', row);
  } else {
    await db.update('plans', row, where: 'id = ?', whereArgs: [p.id]);
  }
}

Future<void> deletePlan(int id) async =>
    (await getDb()).delete('plans', where: 'id = ?', whereArgs: [id]);

Future<List<Reason>> listReasons() async {
  final rows = await (await getDb()).query('reasons', orderBy: 'created_at');
  return [
    for (final r in rows)
      Reason(
        id: r['id'] as int,
        kind:
            ReasonKind.values.asNameMap()[r['kind'] as String] ??
            ReasonKind.text,
        body: r['body'] as String,
        path: r['path'] as String?,
        createdAt: r['created_at'] as int,
      ),
  ];
}

Future<void> insertReason(Reason r) async => (await getDb()).insert('reasons', {
  'kind': r.kind.name,
  'body': r.body,
  'path': r.path,
  'created_at': r.createdAt,
});

Future<void> deleteReason(int id) async =>
    (await getDb()).delete('reasons', where: 'id = ?', whereArgs: [id]);

Future<List<CheckIn>> listCheckIns() async {
  final rows = await (await getDb()).query('checkins', orderBy: 'at DESC');
  return [
    for (final r in rows)
      CheckIn(
        id: r['id'] as int,
        at: r['at'] as int,
        mood: r['mood'] as int,
        urge: r['urge'] as int,
        note: r['note'] as String?,
      ),
  ];
}

Future<void> insertCheckIn(CheckIn c) async => (await getDb()).insert(
  'checkins',
  {'at': c.at, 'mood': c.mood, 'urge': c.urge, 'note': c.note},
);

Future<List<ToolUse>> listToolUses() async {
  final rows = await (await getDb()).query('tool_uses', orderBy: 'at DESC');
  return [
    for (final r in rows)
      if (SosTool.fromId(r['tool'] as String) case final tool?)
        ToolUse(
          tool: tool,
          at: r['at'] as int,
          seconds: r['seconds'] as int,
          outcome: Outcome.fromId(r['outcome'] as String) ?? Outcome.strong,
        ),
  ];
}

Future<void> insertToolUses(List<ToolUse> uses) async {
  final batch = (await getDb()).batch();
  for (final u in uses) {
    batch.insert('tool_uses', {
      'tool': u.tool.name,
      'at': u.at,
      'seconds': u.seconds,
      'outcome': u.outcome.name,
    });
  }
  await batch.commit(noResult: true);
}

// ---------- game ----------

Future<List<LedgerEntry>> listLedger() async {
  final rows = await (await getDb()).query('ledger', orderBy: 'at');
  return [
    for (final r in rows)
      LedgerEntry(
        at: r['at'] as int,
        source: r['source'] as String,
        ref: r['ref'] as String,
        xp: r['xp'] as int,
        coins: r['coins'] as int,
      ),
  ];
}

Future<void> insertLedger(LedgerEntry e) async => (await getDb()).insert(
  'ledger',
  {'source': e.source, 'ref': e.ref, 'at': e.at, 'xp': e.xp, 'coins': e.coins},
  conflictAlgorithm: ConflictAlgorithm.ignore,
);

/// kind → id → when.
Future<Map<String, Map<String, int>>> loadEarned() async {
  final rows = await (await getDb()).query('earned');
  final all = <String, Map<String, int>>{};
  for (final r in rows) {
    (all[r['kind'] as String] ??= {})[r['id'] as String] = r['at'] as int;
  }
  return all;
}

Future<void> insertEarned(String kind, String id, int at) async =>
    (await getDb()).insert('earned', {
      'kind': kind,
      'id': id,
      'at': at,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

/// For things that change their time, such as when Gale said a line.
Future<void> replaceEarned(String kind, String id, int at) async =>
    (await getDb()).insert('earned', {
      'kind': kind,
      'id': id,
      'at': at,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

typedef StormRow = ({
  int weekStart,
  Trigger? trigger,
  int strength,
  int? brokenAt,
});

Future<List<StormRow>> listStorms() async {
  final rows = await (await getDb()).query(
    'storms',
    orderBy: 'week_start DESC',
  );
  return [
    for (final r in rows)
      (
        weekStart: r['week_start'] as int,
        trigger: Trigger.fromId(r['trigger_kind'] as String?),
        strength: r['strength'] as int,
        brokenAt: r['broken_at'] as int?,
      ),
  ];
}

Future<void> saveStorm(StormRow s) async => (await getDb()).insert('storms', {
  'week_start': s.weekStart,
  'trigger_kind': s.trigger?.id,
  'strength': s.strength,
  'broken_at': s.brokenAt,
}, conflictAlgorithm: ConflictAlgorithm.replace);

// ---------- danger zone ----------

const allTables = [
  'events',
  'settings',
  'milestone_selfies',
  'wishlist',
  'prefs',
  'quits',
  'plans',
  'reasons',
  'checkins',
  'tool_uses',
  'ledger',
  'earned',
  'storms',
];

Future<void> resetAllData() async {
  final db = await getDb();
  await db.transaction((txn) async {
    for (final table in allTables) {
      await txn.delete(table);
    }
  });
}
