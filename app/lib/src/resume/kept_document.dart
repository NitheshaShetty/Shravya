// The files that carry a document across a restart (ST-17 plan 3.1, 3.2):
// `kept.json` names it, `ready.json` holds what Ready showed, `place.json`
// the saved place. Each is written to a temporary file, then renamed, so a
// kill mid-write never leaves half a file. A bad or missing file reads as
// nothing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_message.dart';
import '../import/import_state.dart';
import '../import/import_store.dart';
import '../import/quick_check.dart';
import '../start_from/scope_file.dart';

/// Writes [text] to [file] whole: a temporary file, then a rename.
Future<void> writeWhole(File file, String text) async {
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsString(text, flush: true);
  await tmp.rename(file.path);
}

/// The saved place (spec 4.2.3): where to go on, the scope being read
/// then, and whether reading had reached its end.
@immutable
class SavedPlace {
  const SavedPlace(this.position, this.scope, {this.finished = false});

  factory SavedPlace.fromJson(Map<String, dynamic> json) => SavedPlace(
    Position.fromJson(json['position'] as Map<String, dynamic>),
    Scope.fromJson(json['scope'] as Map<String, dynamic>),
    finished: json['finished'] as bool? ?? false,
  );

  final Position position;
  final Scope scope;
  final bool finished;

  Map<String, dynamic> toJson() => {
    'schemaVersion': '1.0',
    'position': position.toJson(),
    'scope': scope.toJson(),
    'finished': finished,
  };

  @override
  bool operator ==(Object other) =>
      other is SavedPlace &&
      other.position == position &&
      jsonEncode(other.scope.toJson()) == jsonEncode(scope.toJson()) &&
      other.finished == finished;

  @override
  int get hashCode =>
      Object.hash(position, jsonEncode(scope.toJson()), finished);

  @override
  String toString() =>
      'SavedPlace($position, ${scope.toJson()['kind']}, finished $finished)';
}

/// The document open when the app started (kept from the last run); set in
/// `main` with an override. After that, [openDocumentProvider] holds the
/// open document.
final keptDocumentProvider = Provider<KeptDocument?>((ref) => null);

/// The open document (ST-18 plan 3.2): the one the preview, reading, the
/// player, Home's card and the lock screen follow. Null when none is open.
final openDocumentProvider = NotifierProvider<OpenDocument, KeptDocument?>(
  OpenDocument.new,
);

class OpenDocument extends Notifier<KeptDocument?> {
  @override
  KeptDocument? build() => ref.read(keptDocumentProvider);

  /// Makes [doc] the open document.
  void open(KeptDocument doc) => state = doc;

  /// Nothing open.
  void close() => state = null;
}

/// What a restart brings back (plan 3.1).
@immutable
class KeptDocument {
  const KeptDocument(this.ready, {this.scope = const WholeScope(), this.place});

  final ImportReady ready;

  /// ST-11's kept scope (`scope.json`).
  final Scope scope;

  /// The saved place, or null when nothing was played yet.
  final SavedPlace? place;

  String get id => ready.info.id!;
}

Map<String, dynamic> readyToJson(ImportReady r) => {
  'schemaVersion': '1.0',
  'name': r.info.name,
  'sizeBytes': r.info.sizeBytes,
  'type': r.info.type?.name,
  'id': r.info.id,
  'pasted': r.info.pasted,
  'pages': r.pages,
  'sections': r.sections,
  'spokenWords': r.spokenWords,
  if (r.note case final n?)
    'note': {'key': n.key, 'count': n.count, 'pages': n.pages},
};

ImportReady readyFromJson(Map<String, dynamic> j) {
  final note = j['note'] as Map<String, dynamic>?;
  final type = j['type'] as String?;
  return ImportReady(
    ImportInfo(
      name: j['name'] as String,
      sizeBytes: j['sizeBytes'] as int,
      type: type == null ? null : DocType.values.byName(type),
      id: j['id'] as String,
      pasted: j['pasted'] as bool? ?? false,
    ),
    j['pages'] as int,
    j['sections'] as int,
    note == null
        ? null
        : ImportMessage(
            note['key'] as String,
            count: note['count'] as int? ?? 0,
            pages: [for (final x in note['pages'] as List? ?? []) x as int],
          ),
    j['spokenWords'] as int? ?? 0,
  );
}

extension KeptFiles on ImportFolder {
  File get readyFile => File(p.join(dir.path, 'ready.json'));
  File get placeFile => File(p.join(dir.path, 'place.json'));

  Future<void> writeReady(ImportReady ready) =>
      writeWhole(readyFile, jsonEncode(readyToJson(ready)));

  Future<ImportReady?> readReady() async {
    try {
      final r = readyFromJson(
        jsonDecode(await readyFile.readAsString()) as Map<String, dynamic>,
      );
      return r.info.id == id ? r : null;
    } on Object {
      return null;
    }
  }

  Future<void> writePlace(SavedPlace place) =>
      writeWhole(placeFile, jsonEncode(place.toJson()));

  /// The saved place; null when none, or the file is bad.
  Future<SavedPlace?> readPlace() async {
    try {
      final json = jsonDecode(await placeFile.readAsString());
      final place = SavedPlace.fromJson(json as Map<String, dynamic>);
      final scope = place.scope.toJson();
      if (validateStructure(ContractKind.scope, scope).isNotEmpty) {
        return null;
      }
      return place;
    } on Object {
      return null;
    }
  }

  Future<void> clearPlace() async {
    if (await placeFile.exists()) await placeFile.delete();
  }
}

extension KeptStore on ImportStore {
  File get keptFile => File(p.join(root.path, 'kept.json'));

  /// Names [id] as the document to open after a restart.
  Future<void> keep(String id) async {
    await root.create(recursive: true);
    await writeWhole(keptFile, jsonEncode({'id': id}));
  }

  /// Forgets the kept document (its folder is deleted by the caller).
  Future<void> forget() async {
    if (await keptFile.exists()) await keptFile.delete();
  }

  /// The kept document's id, or null.
  Future<String?> keptId() async {
    try {
      final json = jsonDecode(await keptFile.readAsString());
      return (json as Map<String, dynamic>)['id'] as String?;
    } on Object {
      return null;
    }
  }

  /// The kept document, if its files are all there and readable (spec
  /// 4.1.4); else null.
  Future<KeptDocument?> openKept() async {
    final id = await keptId();
    if (id == null) return null;
    final f = folder(id);
    if (!await f.manifest.exists()) return null;
    final ready = await f.readReady();
    if (ready == null) return null;
    return KeptDocument(
      ready,
      scope: await f.readScope(),
      place: await f.readPlace(),
    );
  }

  /// At start (plan 3.1): the kept document, with every other folder
  /// removed; or null, with everything removed (as ST-09 did).
  Future<KeptDocument?> startUp() async {
    final kept = await openKept();
    await cleanUp(keep: kept?.id);
    if (kept == null) await forget();
    return kept;
  }
}
