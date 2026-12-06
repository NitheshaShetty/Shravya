// The library on the phone (ST-18 plan 3.1): one import folder per document,
// each with an `item.json` next to ST-17's files. The list is read from the
// folders at start; there is no separate index.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_state.dart';
import '../import/import_store.dart';
import '../import/quick_check.dart';
import '../resume/kept_document.dart';
import '../start_from/scope_file.dart';

/// What `item.json` holds (plan 3.1): the user's changes, the dates, and
/// the facts the list needs without opening the map.
@immutable
class ItemInfo {
  const ItemInfo({
    required this.added,
    required this.pages,
    required this.pageKind,
    this.mapTitle = '',
    this.language = 'unknown',
    this.title,
    this.favourite = false,
    this.lastPlayed,
  });

  factory ItemInfo.fromJson(Map<String, dynamic> j) => ItemInfo(
    added: DateTime.parse(j['added'] as String),
    pages: j['pages'] as int,
    pageKind: PageKind.values.byName(j['pageKind'] as String),
    mapTitle: j['mapTitle'] as String? ?? '',
    language: j['language'] as String? ?? 'unknown',
    title: j['title'] as String?,
    favourite: j['favourite'] as bool? ?? false,
    lastPlayed: switch (j['lastPlayed']) {
      final String s => DateTime.parse(s),
      _ => null,
    },
  );

  /// When the import became Ready.
  final DateTime added;

  /// The map's page count and kind (ST-10's page words).
  final int pages;
  final PageKind pageKind;

  /// The map's own title; may be empty.
  final String mapTitle;

  /// The map's language, for the voice ST-12 would choose.
  final String language;

  /// The user's name for it (Rename), or null.
  final String? title;
  final bool favourite;

  /// When reading last started on it, or null when never played.
  final DateTime? lastPlayed;

  Map<String, dynamic> toJson() => {
    'schemaVersion': '1.0',
    'added': added.toUtc().toIso8601String(),
    'pages': pages,
    'pageKind': pageKind.name,
    'mapTitle': mapTitle,
    'language': language,
    'title': title,
    'favourite': favourite,
    'lastPlayed': lastPlayed?.toUtc().toIso8601String(),
  };

  ItemInfo copyWith({String? title, bool? favourite, DateTime? lastPlayed}) =>
      ItemInfo(
        added: added,
        pages: pages,
        pageKind: pageKind,
        mapTitle: mapTitle,
        language: language,
        title: title ?? this.title,
        favourite: favourite ?? this.favourite,
        lastPlayed: lastPlayed ?? this.lastPlayed,
      );

  /// The item facts from a map's JSON, with [ready] when the map can't be
  /// read (a damaged file still lists, with the pages Ready showed).
  static ItemInfo fromManifestJson(
    Object? json,
    ImportReady ready,
    DateTime added,
  ) {
    try {
      final j = json! as Map<String, dynamic>;
      return ItemInfo(
        added: added,
        pages: (j['totals'] as Map<String, dynamic>)['pages'] as int,
        pageKind: PageKind.values.byName(j['pageKind'] as String),
        mapTitle: j['title'] as String? ?? '',
        language: j['language'] as String? ?? 'unknown',
      );
    } on Object {
      return ItemInfo(
        added: added,
        pages: ready.pages,
        pageKind: switch (ready.info.type) {
          DocType.docx => PageKind.approximate,
          DocType.txt || null => PageKind.virtual,
          DocType.pdf => PageKind.pdf,
        },
      );
    }
  }
}

/// One document in the library (plan 3.4).
@immutable
class LibraryItem {
  const LibraryItem({
    required this.ready,
    required this.info,
    this.scope = const WholeScope(),
    this.place,
    this.sizeBytes = 0,
  });

  final ImportReady ready;
  final ItemInfo info;

  /// ST-11's "Start from" choice.
  final Scope scope;

  /// ST-17's saved place, or null when never played.
  final SavedPlace? place;

  /// The folder's size on the phone.
  final int sizeBytes;

  String get id => ready.info.id!;

  /// The shown title: the user's name, else the map's, else the file's.
  String get title => info.title ?? shownTitle(info.mapTitle, ready.info.name);

  /// What a restart or "open" brings back (ST-17).
  KeptDocument get document => KeptDocument(ready, scope: scope, place: place);

  LibraryItem copyWith({ItemInfo? info, SavedPlace? place}) => LibraryItem(
    ready: ready,
    info: info ?? this.info,
    scope: scope,
    place: place ?? this.place,
    sizeBytes: sizeBytes,
  );
}

/// The map's title, or the file name when the map has none (ST-10).
String shownTitle(String mapTitle, String fileName) =>
    mapTitle.trim().isEmpty ? fileName : mapTitle;

/// What the start finds (plan 3.1).
class LibraryLoad {
  const LibraryLoad(this.items, this.open);
  final List<LibraryItem> items;

  /// The document open when the app closed, if it is still there.
  final KeptDocument? open;
}

extension LibraryFiles on ImportFolder {
  File get itemFile => File(p.join(dir.path, 'item.json'));

  Future<void> writeItem(ItemInfo info) =>
      writeWhole(itemFile, jsonEncode(info.toJson()));

  /// The item facts; null when missing or bad.
  Future<ItemInfo?> readItem() async {
    try {
      return ItemInfo.fromJson(
        jsonDecode(await itemFile.readAsString()) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }

  /// The item facts for a document that just became Ready (plan 3.3).
  Future<ItemInfo> newItem(ImportReady ready, DateTime added) async {
    Object? json;
    try {
      json = jsonDecode(await manifest.readAsString());
    } on Object {
      json = null;
    }
    return ItemInfo.fromManifestJson(json, ready, added);
  }

  /// The size of every file in the folder.
  Future<int> size() async {
    var total = 0;
    try {
      await for (final e in dir.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
    } on FileSystemException {
      // A file removed while counting: count what is left.
    }
    return total;
  }
}

extension LibraryStore on ImportStore {
  /// At start (plan 3.1): every folder with a map and `ready.json` is an
  /// item; one without `item.json` (ST-17's kept document) gets one; every
  /// other folder is removed. The open document is the one `kept.json`
  /// names, if it is still there.
  Future<LibraryLoad> load() async {
    final items = <LibraryItem>[];
    if (await root.exists()) {
      await for (final e in root.list()) {
        if (e is! Directory) continue;
        final item = await _item(folder(p.basename(e.path)));
        if (item == null) {
          await _remove(e);
        } else {
          items.add(item);
        }
      }
    }
    final keptId = await this.keptId();
    final open = items.where((i) => i.id == keptId).firstOrNull;
    if (open == null) await forget();
    return LibraryLoad(items, open?.document);
  }

  Future<LibraryItem?> _item(ImportFolder f) async {
    if (!await f.manifest.exists()) return null;
    final ready = await f.readReady();
    if (ready == null) return null;
    var info = await f.readItem();
    if (info == null) {
      info = await f.newItem(ready, (await f.manifest.stat()).modified);
      try {
        await f.writeItem(info);
      } on Object {
        // Listed anyway; written again at the next start.
      }
    }
    return LibraryItem(
      ready: ready,
      info: info,
      scope: await f.readScope(),
      place: await f.readPlace(),
      sizeBytes: await f.size(),
    );
  }

  static Future<void> _remove(Directory d) async {
    try {
      await d.delete(recursive: true);
    } on FileSystemException {
      // Tried again at the next start.
    }
  }
}
