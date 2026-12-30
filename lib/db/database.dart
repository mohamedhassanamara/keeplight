import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The real database. Demo profiles (debug only) point this at their own file.
String dbName = 'intercept.db';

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
];

Future<void> _migrate(Database db, int from, int to) async {
  // sqflite wraps onCreate/onUpgrade in one transaction, so a crash never
  // leaves a half-upgraded schema.
  for (var version = from; version < to; version++) {
    for (final statement in migrations[version]) {
      await db.execute(statement);
    }
  }
}

Future<Database>? _dbFuture;

/// Opens the database once and shares the same connection everywhere.
Future<Database> getDb() {
  return _dbFuture ??=
      () async {
        final path = p.join(await getDatabasesPath(), dbName);
        return openDatabase(
          path,
          version: migrations.length,
          onConfigure: (db) async {
            await db.rawQuery('PRAGMA journal_mode = WAL');
          },
          onCreate: (db, version) => _migrate(db, 0, version),
          onUpgrade: _migrate,
        );
      }().catchError((Object error) {
        _dbFuture = null; // allow a retry on the next call
        throw error;
      });
}
