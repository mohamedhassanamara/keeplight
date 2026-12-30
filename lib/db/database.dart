import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The real database. Demo profiles (debug only) point this at their own file.
String dbName = 'keeplight.db';

/// Each entry moves the schema up by one version. Never edit a shipped entry;
/// append a new one instead. sqflite runs one statement per call, so each
/// migration is a list of statements.
/// Note: "trigger" is a reserved SQL word, so the column is named trigger_kind.
const List<List<String>> migrations = [
  // v1
  [
    '''
    CREATE TABLE IF NOT EXISTS settings (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      cigs_per_day REAL NOT NULL,
      pack_price REAL NOT NULL,
      cigs_per_pack INTEGER NOT NULL,
      currency TEXT NOT NULL,
      quit_at INTEGER NOT NULL,
      danger_windows TEXT NOT NULL,
      voice_note_uri TEXT,
      onboarded INTEGER NOT NULL DEFAULT 0
    )''',
    '''
    CREATE TABLE IF NOT EXISTS events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      type TEXT NOT NULL CHECK (type IN ('resisted', 'slip')),
      at INTEGER NOT NULL,
      cigarettes INTEGER NOT NULL DEFAULT 0,
      trigger_kind TEXT,
      missing_countermeasure TEXT,
      source TEXT NOT NULL DEFAULT 'manual',
      note TEXT
    )''',
    'CREATE INDEX IF NOT EXISTS idx_events_at ON events (at)',
    '''
    CREATE TABLE IF NOT EXISTS milestone_selfies (
      milestone_id TEXT PRIMARY KEY NOT NULL,
      uri TEXT NOT NULL,
      taken_at INTEGER NOT NULL
    )''',
    '''
    CREATE TABLE IF NOT EXISTS wishlist (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      price REAL NOT NULL,
      created_at INTEGER NOT NULL
    )''',
  ],
  // v2: reminders preference
  [
    'ALTER TABLE settings ADD COLUMN reminders_enabled INTEGER NOT NULL DEFAULT 0',
  ],
  // v3: next level
  [
    'ALTER TABLE events ADD COLUMN intensity INTEGER',
    'ALTER TABLE events ADD COLUMN outcome TEXT',
    'ALTER TABLE events ADD COLUMN place TEXT',
    'ALTER TABLE wishlist ADD COLUMN reached_at INTEGER',
    'CREATE TABLE prefs (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL)',
    '''
    CREATE TABLE quits (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      start_at INTEGER NOT NULL,
      end_at INTEGER
    )''',
    // The quit in progress becomes the first entry of the history.
    'INSERT INTO quits (start_at) SELECT quit_at FROM settings WHERE onboarded = 1',
    '''
    CREATE TABLE plans (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      trigger_kind TEXT NOT NULL,
      if_text TEXT NOT NULL,
      then_text TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    )''',
    '''
    CREATE TABLE reasons (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kind TEXT NOT NULL,
      body TEXT NOT NULL,
      path TEXT,
      created_at INTEGER NOT NULL
    )''',
    '''
    CREATE TABLE checkins (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      at INTEGER NOT NULL,
      mood INTEGER NOT NULL,
      urge INTEGER NOT NULL,
      note TEXT
    )''',
    '''
    CREATE TABLE tool_uses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tool TEXT NOT NULL,
      at INTEGER NOT NULL,
      seconds INTEGER NOT NULL,
      outcome TEXT NOT NULL
    )''',
    '''
    CREATE TABLE ledger (
      source TEXT NOT NULL,
      ref TEXT NOT NULL,
      at INTEGER NOT NULL,
      xp INTEGER NOT NULL,
      coins INTEGER NOT NULL,
      PRIMARY KEY (source, ref)
    )''',
    // Milestones, returned animals, shop items, lessons, quests, ranks shown:
    // everything that is earned once and never taken back.
    '''
    CREATE TABLE earned (
      kind TEXT NOT NULL,
      id TEXT NOT NULL,
      at INTEGER NOT NULL,
      PRIMARY KEY (kind, id)
    )''',
    '''
    CREATE TABLE storms (
      week_start INTEGER PRIMARY KEY NOT NULL,
      trigger_kind TEXT,
      strength INTEGER NOT NULL,
      broken_at INTEGER
    )''',
  ],
];

/// Public for the migration tests.
Future<void> migrate(Database db, int from, int to) async {
  // sqflite wraps onCreate/onUpgrade in one transaction, so a crash never
  // leaves a half-upgraded schema.
  for (var version = from; version < to; version++) {
    for (final statement in migrations[version]) {
      await db.execute(statement);
    }
  }
}

Future<Database>? _dbFuture;

Future<String> databaseFile() async => p.join(await getDatabasesPath(), dbName);

/// Closes the shared connection, for replacing the file during a restore.
Future<void> closeDb() async {
  final open = _dbFuture;
  _dbFuture = null;
  if (open != null) await (await open).close();
}

/// Opens the database once and shares the same connection everywhere.
Future<Database> getDb() {
  return _dbFuture ??=
      () async {
        return openDatabase(
          await databaseFile(),
          version: migrations.length,
          onConfigure: (db) async {
            await db.rawQuery('PRAGMA journal_mode = WAL');
          },
          onCreate: (db, version) => migrate(db, 0, version),
          onUpgrade: migrate,
        );
      }().catchError((Object error) {
        _dbFuture = null; // allow a retry on the next call
        throw error;
      });
}
