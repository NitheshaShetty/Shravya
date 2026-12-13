// The private folders that hold an import: the copy of the file, the map and
// the text chunks (spec 4.7, plan 4.1). Nothing here leaves the phone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../privacy/backup_exclusion.dart';
import 'import_message.dart';

/// One import's folder: `<root>/<documentId>/`.
class ImportFolder {
  ImportFolder(this.dir);

  final Directory dir;

  String get id => p.basename(dir.path);
  Directory get chunks => Directory(p.join(dir.path, 'chunks'));
  File get manifest => File(p.join(dir.path, 'manifest.json'));
  File source(String extension) => File(p.join(dir.path, 'source.$extension'));

  /// Writes one chunk as `chunks/0001.json`.
  Future<void> writeChunk(TextChunk chunk) async {
    await chunks.create(recursive: true);
    final name = '${chunk.chunk.toString().padLeft(4, '0')}.json';
    await _write(File(p.join(chunks.path, name)), chunk.toJson());
  }

  /// Writes the map. [json] lets the caller adjust it first (pasted text).
  Future<void> writeManifest(Map<String, dynamic> json) =>
      _write(manifest, json);

  /// Removes the chunks written so far (reading was cancelled or failed).
  Future<void> clearOutput() async {
    if (await chunks.exists()) await chunks.delete(recursive: true);
    if (await manifest.exists()) await manifest.delete();
  }

  Future<void> _write(File f, Map<String, dynamic> json) =>
      guardSpace(() => f.writeAsString(jsonEncode(json), flush: true));
}

class ImportStore {
  ImportStore(this.root);

  /// The store under the app's private support folder. The folder is
  /// made if needed and marked "do not back up" at every start (ST-25
  /// spec 4.3, 5).
  static Future<ImportStore> open({BackupExclusion? backup}) async {
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'imports'));
    await prepare(root, backup ?? BackupExclusion());
    return ImportStore(root);
  }

  /// Makes [root] and marks it; never throws for the mark.
  @visibleForTesting
  static Future<void> prepare(Directory root, BackupExclusion backup) async {
    try {
      await root.create(recursive: true);
    } on FileSystemException {
      // Made later by the first import; marked at the next start.
      return;
    }
    await backup.exclude(root);
  }

  final Directory root;

  /// The folder of import [id] (it may not exist).
  ImportFolder folder(String id) =>
      ImportFolder(Directory(p.join(root.path, id)));

  /// A new, empty folder for [id].
  Future<ImportFolder> create(String id) async {
    final dir = Directory(p.join(root.path, id));
    await guardSpace(() => dir.create(recursive: true));
    return ImportFolder(dir);
  }

  /// Puts the picked file into [folder] as `source.<extension>`. With
  /// [move], the file is moved (the picker's own cache copy), else copied.
  Future<File> bringIn(
    ImportFolder folder,
    String from,
    String extension, {
    bool move = false,
  }) async {
    final target = folder.source(extension);
    final src = File(from);
    return guardSpace(() async {
      if (move) {
        try {
          return await src.rename(target.path);
        } on FileSystemException {
          // Another drive or volume: copy, then remove the cache copy.
          final copy = await src.copy(target.path);
          await _tryDelete(src);
          return copy;
        }
      }
      return src.copy(target.path);
    });
  }

  /// Deletes the import [id] and everything in it.
  Future<void> delete(String id) async {
    final dir = Directory(p.join(root.path, id));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Deletes every import except [keep] (left over from a closed app).
  Future<void> cleanUp({String? keep}) async {
    if (!await root.exists()) return;
    await for (final e in root.list()) {
      if (e is Directory && p.basename(e.path) != keep) {
        await e.delete(recursive: true);
      }
    }
  }

  static Future<void> _tryDelete(File f) async {
    try {
      await f.delete();
    } on FileSystemException {
      // The picker's cache is cleaned by the system anyway.
    }
  }
}

/// Runs [action]; a "disk full" error becomes the `import.noSpace` message
/// (spec 5). Other errors pass through.
Future<T> guardSpace<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on FileSystemException catch (e) {
    if (isNoSpace(e)) throw const ImportFailure(ImportMessages.noSpace);
    rethrow;
  }
}

/// True for "no space left": ENOSPC (28) on Android, iOS and Linux;
/// ERROR_HANDLE_DISK_FULL (39) and ERROR_DISK_FULL (112) on Windows.
bool isNoSpace(FileSystemException e) {
  final code = e.osError?.errorCode;
  return code == 28 || code == 39 || code == 112;
}
