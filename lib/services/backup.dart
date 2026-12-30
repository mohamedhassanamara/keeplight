import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../db/database.dart';
import 'media.dart';

enum BackupProblem { notABackup, damaged, newer }

class BackupException implements Exception {
  const BackupException(this.problem);
  final BackupProblem problem;
  @override
  String toString() => 'BackupException(${problem.name})';
}

/// A full copy of what the user made: the database, photos and recordings, in
/// one ordinary zip file. It is not encrypted, and the screen says so.
abstract final class Backup {
  static const mediaFolders = ['selfies', 'voice', 'reasons'];
  static const _manifest = 'keeplight.json';
  static const _database = 'keeplight.db';

  static Future<File> export(DateTime now) async {
    final db = await getDb();
    // Everything recent sits in the write-ahead log until this.
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    final date = now.toIso8601String().substring(0, 10);
    final path = p.join(Media.temp, 'Keeplight $date.zip');
    final zip = ZipFileEncoder()..create(path);
    zip.addArchiveFile(
      ArchiveFile.string(
        _manifest,
        jsonEncode({
          'app': 'keeplight',
          'schema': migrations.length,
          'createdAt': now.millisecondsSinceEpoch,
        }),
      ),
    );
    await zip.addFile(File(await databaseFile()), _database);
    for (final folder in mediaFolders) {
      final dir = Directory(p.join(Media.root, folder));
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync().whereType<File>()) {
        await zip.addFile(f, '$folder/${p.basename(f.path)}');
      }
    }
    await zip.close();
    return File(path);
  }

  /// Replaces everything with the content of [file]. The new data is checked
  /// first, and the old data comes back if anything goes wrong on the way.
  static Future<void> restore(File file) async {
    final work = Directory(
      p.join(Media.temp, 'restore-${DateTime.now().microsecondsSinceEpoch}'),
    )..createSync(recursive: true);
    try {
      await _unpack(file, work);
      await _check(p.join(work.path, _database));
      await _swap(work);
    } finally {
      if (work.existsSync()) work.deleteSync(recursive: true);
    }
  }

  static Future<void> _unpack(File file, Directory work) async {
    final Archive archive;
    final input = InputFileStream(file.path);
    try {
      archive = ZipDecoder().decodeStream(input);
      final manifest = archive.findFile(_manifest);
      if (manifest == null) {
        throw const BackupException(BackupProblem.notABackup);
      }
      final info = jsonDecode(
        utf8.decode(manifest.readBytes()!),
      ) as Map<String, dynamic>;
      if (info['app'] != 'keeplight') {
        throw const BackupException(BackupProblem.notABackup);
      }
      if ((info['schema'] as int) > migrations.length) {
        throw const BackupException(BackupProblem.newer);
      }
      for (final f in archive.files.where((f) => f.isFile)) {
        // Only names this app writes: a crafted zip cannot leave the folder.
        final parts = p.posix.split(f.name);
        final ours =
            f.name == _database ||
            (parts.length == 2 &&
                mediaFolders.contains(parts[0]) &&
                parts[1] == p.basename(parts[1]) &&
                !parts[1].startsWith('.'));
        if (!ours) continue;
        final out = File(p.joinAll([work.path, ...parts]));
        out.parent.createSync(recursive: true);
        out.writeAsBytesSync(f.readBytes()!);
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(BackupProblem.notABackup);
    } finally {
      await input.close();
    }
  }

  static Future<void> _check(String path) async {
    if (!File(path).existsSync()) {
      throw const BackupException(BackupProblem.damaged);
    }
    try {
      final db = await openDatabase(
        path,
        readOnly: true,
        singleInstance: false,
      );
      try {
        final ok = await db.rawQuery('PRAGMA integrity_check');
        await db.query('settings', limit: 1);
        await db.query('events', limit: 1);
        if (ok.first.values.first != 'ok') {
          throw const BackupException(BackupProblem.damaged);
        }
        if (await db.getVersion() > migrations.length) {
          throw const BackupException(BackupProblem.newer);
        }
      } finally {
        await db.close();
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(BackupProblem.damaged);
    }
  }

  static Future<void> _swap(Directory work) async {
    await closeDb();
    final live = await databaseFile();
    final pairs = [
      (File(live) as FileSystemEntity, p.join(work.path, _database)),
      for (final f in mediaFolders)
        (Directory(p.join(Media.root, f)), p.join(work.path, f)),
    ];
    const aside = '.before-restore';
    // The log belongs to the old database file and must not meet the new one.
    for (final ext in ['-wal', '-shm']) {
      final f = File('$live$ext');
      if (f.existsSync()) f.deleteSync();
    }
    try {
      for (final (now, _) in pairs) {
        if (now.existsSync()) now.renameSync('${now.path}$aside');
      }
      for (final (now, next) in pairs) {
        if (FileSystemEntity.isFileSync(next)) {
          File(next).copySync(now.path);
        } else if (Directory(next).existsSync()) {
          Directory(now.path).createSync(recursive: true);
          for (final f in Directory(next).listSync().whereType<File>()) {
            f.copySync(p.join(now.path, p.basename(f.path)));
          }
        }
      }
      await getDb(); // runs the migrations of an older backup
    } catch (_) {
      await closeDb();
      for (final (now, _) in pairs) {
        final old = now is File
            ? File('${now.path}$aside') as FileSystemEntity
            : Directory('${now.path}$aside');
        if (!old.existsSync()) continue;
        if (now.existsSync()) now.deleteSync(recursive: true);
        old.renameSync(now.path);
      }
      await getDb();
      throw const BackupException(BackupProblem.damaged);
    }
    for (final (now, _) in pairs) {
      final old = now is File
          ? File('${now.path}$aside') as FileSystemEntity
          : Directory('${now.path}$aside');
      if (old.existsSync()) old.deleteSync(recursive: true);
    }
  }
}
