// The library in memory (ST-18 plan 3.2, 3.4): every document, and opening,
// renaming, starring and deleting them. Each change is written to the
// item's folder first; the list changes only when the write worked.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../import/import_controller.dart';
import '../import/import_store.dart';
import '../preview/preview_controller.dart';
import '../reading/reading_controller.dart';
import '../resume/kept_document.dart';
import '../start_from/scope_file.dart';
import 'library_lines.dart';
import 'library_store.dart';

/// The items found at start; set in `main` with an override.
final startLibraryProvider = Provider<List<LibraryItem>>((ref) => const []);

/// The clock for dates added and last played; tests set it.
final libraryClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final libraryProvider = NotifierProvider<Library, List<LibraryItem>>(
  Library.new,
);

/// The open document's shown title (plan 3.6): its name after a rename,
/// else the map's title, else the file name. The preview, the player,
/// Home's card and the lock screen show this.
final documentTitleProvider = Provider<String?>((ref) {
  final id = ref.watch(readyImportIdProvider);
  if (id == null) return null;
  final listed = ref.watch(
    libraryProvider.select(
      (l) => l.where((i) => i.id == id).firstOrNull?.title,
    ),
  );
  if (listed != null) return listed;
  final map = ref.watch(previewDocumentProvider).value?.map;
  return map == null ? null : shownTitle(map.title, map.source.fileName);
});

class Library extends Notifier<List<LibraryItem>> {
  @override
  List<LibraryItem> build() => ref.read(startLibraryProvider);

  ImportStore get _store => ref.read(importStoreProvider);

  LibraryItem? item(String id) => state.where((i) => i.id == id).firstOrNull;

  /// A document that just became Ready (plan 3.3): listed, then opened.
  Future<void> addAndOpen(LibraryItem item) async {
    state = [...state.where((i) => i.id != item.id), item];
    await _open(item.document);
    final size = await _store.folder(item.id).size();
    _replace(
      item.id,
      (i) => LibraryItem(
        ready: i.ready,
        info: i.info,
        scope: i.scope,
        place: i.place,
        sizeBytes: size,
      ),
    );
  }

  /// Opens [id] (plan 3.2), reading its files again. False when they can't
  /// be read (spec 7: "This document can't be opened").
  Future<bool> open(String id) async {
    if (ref.read(openDocumentProvider)?.id == id) return true;
    final f = _store.folder(id);
    final ready = await f.readReady();
    if (ready == null || !await f.manifest.exists()) return false;
    await _open(
      KeptDocument(
        ready,
        scope: await f.readScope(),
        place: await f.readPlace(),
      ),
    );
    return true;
  }

  /// Stops what is being read (its place is saved, as on Stop), then opens
  /// [doc] and names it in `kept.json`.
  Future<void> _open(KeptDocument doc) async {
    await _stopReading();
    ref.read(openDocumentProvider.notifier).open(doc);
    try {
      await _store.keep(doc.id);
    } on Object {
      // Opened for this run; the next start opens the last one kept.
    }
  }

  Future<void> _stopReading() async {
    final r = ref.read(readingProvider);
    if (r.active || r.status == ReadingStatus.paused) {
      await ref.read(readingProvider.notifier).stop();
    }
  }

  /// Rename (spec 4.5.2). False when it couldn't be saved.
  Future<bool> rename(String id, String title) =>
      _change(id, (info) => info.copyWith(title: title));

  /// Favourite (spec 4.5.3). False when it couldn't be saved.
  Future<bool> setFavourite(String id, bool on) =>
      _change(id, (info) => info.copyWith(favourite: on));

  /// Reading started on [id]: its "last played" date. A failed write keeps
  /// it for this run.
  Future<void> touch(String id) async {
    await _change(
      id,
      (info) => info.copyWith(lastPlayed: ref.read(libraryClockProvider)()),
      keepOnFailure: true,
    );
  }

  /// The place saver wrote [place] for [id] (plan 3.4); null: cleared.
  void placeSaved(String id, SavedPlace? place) => _replace(
    id,
    (i) => LibraryItem(
      ready: i.ready,
      info: i.info,
      scope: i.scope,
      place: place,
      sizeBytes: i.sizeBytes,
    ),
  );

  /// Delete (spec 4.5.4): closes it if open, then removes its files.
  /// `item.json` and `ready.json` go first, so a folder left half deleted
  /// is not an item at the next start, which removes the rest.
  Future<void> delete(String id) async {
    if (ref.read(openDocumentProvider)?.id == id) {
      await _stopReading();
      ref.read(openDocumentProvider.notifier).close();
      try {
        await _store.forget();
      } on Object {
        // kept.json then names a folder that is gone: nothing opens.
      }
    }
    state = [...state.where((i) => i.id != id)];
    ref.invalidate(libraryFactsProvider(id));
    final f = _store.folder(id);
    try {
      if (await f.itemFile.exists()) await f.itemFile.delete();
      if (await f.readyFile.exists()) await f.readyFile.delete();
      await _store.delete(id);
    } on Object {
      // The rest goes at the next start.
    }
  }

  Future<bool> _change(
    String id,
    ItemInfo Function(ItemInfo) change, {
    bool keepOnFailure = false,
  }) async {
    final i = item(id);
    if (i == null) return false;
    final info = change(i.info);
    try {
      await _store.folder(id).writeItem(info);
    } on Object {
      if (!keepOnFailure) return false;
    }
    _replace(id, (i) => i.copyWith(info: info));
    return true;
  }

  void _replace(String id, LibraryItem Function(LibraryItem) change) {
    if (item(id) == null) return;
    state = [for (final i in state) i.id == id ? change(i) : i];
  }
}
