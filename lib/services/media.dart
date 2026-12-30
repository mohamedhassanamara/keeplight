import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Files are referenced by paths RELATIVE to the documents folder ("voice/x.m4a").
/// The absolute container path can change on iOS after an app update.
abstract final class Media {
  static late String _documentsPath;
  static late String _tempPath;

  /// Call once at startup so the rest of the API can stay synchronous.
  /// [subfolder] keeps the files of a demo profile apart from the real ones.
  static Future<void> init({String? subfolder}) async {
    _documentsPath = (await getApplicationDocumentsDirectory()).path;
    if (subfolder != null) {
      _documentsPath = p.join(_documentsPath, subfolder);
    }
    _tempPath = (await getTemporaryDirectory()).path;
  }

  /// The folder everything relative is relative to.
  static String get root => _documentsPath;
  static String get temp => _tempPath;

  /// For tests.
  static void useFolders(String documents, String temp) {
    _documentsPath = documents;
    _tempPath = temp;
  }

  static File resolve(String relativePath) =>
      File(p.joinAll([_documentsPath, ...relativePath.split('/')]));

  static bool exists(String? relativePath) {
    if (relativePath == null) return false;
    try {
      return resolve(relativePath).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// A fresh path in the cache folder for a temporary recording.
  static String tempFile(String baseName, String extension) => p.join(
    _tempPath,
    '$baseName-${DateTime.now().millisecondsSinceEpoch}$extension',
  );

  /// Copies a temporary file into `documents/<folder>/` and returns its relative path.
  static Future<String> importIntoDocuments(
    String sourcePath,
    String folder,
    String baseName,
  ) async {
    final directory = Directory(p.join(_documentsPath, folder));
    await directory.create(recursive: true);
    final fileName =
        '$baseName-${DateTime.now().millisecondsSinceEpoch}${p.extension(sourcePath)}';
    await File(sourcePath).copy(p.join(directory.path, fileName));
    deleteTemp(sourcePath);
    return '$folder/$fileName';
  }

  static void deleteDocumentFile(String? relativePath) {
    if (relativePath == null) return;
    try {
      final file = resolve(relativePath);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // Already gone: nothing to do.
    }
  }

  static void deleteTemp(String? path) {
    if (path == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // Temporary files may already have been purged by the OS.
    }
  }

  static void deleteDocumentFolder(String folder) {
    try {
      final directory = Directory(p.join(_documentsPath, folder));
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    } catch (_) {
      // Nothing to delete.
    }
  }
}
