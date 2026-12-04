// "Start listening from here" (ST-10 spec 4.5, plan 3.1): the chosen start
// is an ST-01 position kept as `start.json` in the import folder.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import '../import/import_store.dart';

/// The start of [block] in the document [map] describes.
Position positionAt(Manifest map, Block block, {DateTime? now}) => Position(
  documentId: map.documentId,
  fingerprint: map.fingerprint,
  block: block.id,
  offset: 0,
  page: block.page,
  section: block.section,
  updatedAt: manifestTimestamp(now ?? DateTime.now().toUtc()),
);

/// Whether [block] can be chosen as the start (only spoken text, 4.5).
bool canStartAt(Block block) => block.role == BlockRole.body;

extension StartFile on ImportFolder {
  File get startFile => File(p.join(dir.path, 'start.json'));

  Future<void> writeStart(Position start) =>
      startFile.writeAsString(jsonEncode(start.toJson()), flush: true);

  /// The kept start, or `null` when none was chosen (or the file is bad).
  Future<Position?> readStart() async {
    try {
      return Position.fromJson(
        jsonDecode(await startFile.readAsString()) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }
}
