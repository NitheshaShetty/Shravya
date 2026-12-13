// The import flow (plan 4.3): pick, check, copy, read, and drop.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:uuid/uuid.dart';

import 'document_picker.dart';
import 'document_reader.dart';
import 'import_limits.dart';
import 'import_message.dart';
import 'import_state.dart';
import 'import_store.dart';
import 'quick_check.dart';
import '../library/library.dart';
import '../library/library_store.dart';
import '../resume/kept_document.dart';

/// The store; set in `main` (and in tests) with an override.
final importStoreProvider = Provider<ImportStore>(
  (ref) => throw UnimplementedError('importStoreProvider is set in main'),
);

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => FilePickerDocumentPicker(),
);

final documentReaderProvider = Provider<DocumentReader>((ref) {
  final reader = ExtractorDocumentReader();
  ref.onDispose(reader.close);
  return reader;
});

final importControllerProvider =
    NotifierProvider<ImportController, ImportState>(ImportController.new);

/// The name of a pasted text: its first line, up to 60 characters, or
/// [fallback] when that line is empty (Q4). A longer line is cut after its
/// last whole word in those 60 characters (inside a word only when there is
/// no space in them) and ends with "…".
String pastedTitle(String text, String fallback) {
  final first = text.trimLeft().split(RegExp(r'\r\n|\r|\n')).first.trim();
  if (first.isEmpty) return fallback;
  final runes = first.runes.toList();
  const max = ImportLimits.pastedTitleLength;
  if (runes.length <= max) return first;
  var cut = String.fromCharCodes(runes.take(max));
  final cutInWord = runes[max] != 0x20 && !cut.endsWith(' ');
  final space = cut.lastIndexOf(' ');
  if (cutInWord && space > 0) cut = cut.substring(0, space);
  return '${cut.trimRight()}…';
}

class ImportController extends Notifier<ImportState> {
  /// Bumped on every new step, so a late result of an old one is ignored.
  int _run = 0;
  CancelToken? _cancel;

  /// The read in progress, also after Cancel until the reader has stopped
  /// and cleaned up, so a new read never shares the folder with it.
  Future<void>? _reading;

  ImportStore get _store => ref.read(importStoreProvider);

  @override
  ImportState build() {
    ref.onDispose(() => _cancel?.cancel());
    // Only the import in progress lives here; the open document is in
    // openDocumentProvider (ST-18 plan 3.3).
    return const ImportIdle();
  }

  /// Opens the picker. Closing it without a file changes nothing.
  Future<void> pickFile() async {
    final picked = await ref.read(documentPickerProvider).pick();
    if (picked == null) return;
    final run = await _startOver();
    state = ImportCopying(picked.name);
    final checked = await _checkAndCopy(picked);
    if (run == _run) state = checked;
  }

  /// Turns [text] into a text document and reads it.
  Future<void> pasteText(String text, {required String fallbackTitle}) async {
    final run = await _startOver();
    final title = pastedTitle(text, fallbackTitle);
    final id = const Uuid().v4();
    try {
      final folder = await _store.create(id);
      final file = folder.source(DocType.txt.extension);
      await guardSpace(() => file.writeAsString(text, flush: true));
      if (run != _run) return;
      final info = ImportInfo(
        name: title,
        sizeBytes: await file.length(),
        type: DocType.txt,
        id: id,
        pasted: true,
      );
      state = ImportChecked(info);
      await read();
    } on ImportFailure catch (e) {
      await _store.delete(id);
      if (run == _run) {
        state = ImportChecked(ImportInfo(name: title, sizeBytes: 0), e.message);
      }
    }
  }

  /// Continue: reads the checked file.
  Future<void> read() async {
    final s = state;
    if (s is! ImportChecked || s.problem != null || s.info.id == null) return;
    final info = s.info;
    final run = ++_run;
    final cancel = _cancel = CancelToken();
    final folder = _store.folder(info.id!);
    state = ImportReading(info);
    final done = Completer<void>();
    final before = _reading;
    _reading = done.future;
    try {
      // An old read (cancelled) may still be cleaning up (ST-20 plan 3.2).
      if (before != null) await before;
      if (run != _run) return;
      // Output of an earlier read (cancelled, failed) never mixes in.
      await folder.clearOutput();
      if (run != _run) return;
      await _readInto(info, run, cancel, folder);
    } finally {
      done.complete();
      if (identical(_reading, done.future)) _reading = null;
    }
  }

  Future<void> _readInto(
    ImportInfo info,
    int run,
    CancelToken cancel,
    ImportFolder folder,
  ) async {
    final sink = StoreSink(
      folder,
      cancel,
      pastedTitle: info.pasted ? info.name : null,
    );
    ImportState next;
    try {
      final result = await ref
          .read(documentReaderProvider)
          .read(
            info.type!,
            ExtractionInput(
              path: folder.source(info.type!.extension).path,
              fileName: info.pasted ? '${info.name}.txt' : info.name,
              documentId: info.id!,
            ),
            sink,
            cancel: cancel,
            onProgress: (p) {
              if (run == _run) {
                state = ImportReading(
                  info,
                  page: p.page,
                  pageCount: p.pageCount,
                );
              }
            },
          );
      next = sink.failure != null
          ? ImportProblem(info, sink.failure!.message)
          : _afterReading(info, result, sink.spokenWords);
    } on ExtractionException catch (e) {
      if (run != _run) return; // Cancelled by the user: already handled.
      await folder.clearOutput();
      next = ImportProblem(
        info,
        sink.failure?.message ?? ImportMessage.error(e.code),
      );
    } finally {
      if (identical(_cancel, cancel)) _cancel = null;
    }
    if (run != _run) return;
    state = next;
    if (next is ImportReady) await _keep(next);
  }

  /// Ready: kept for the next start (ST-17 plan 3.1). A failure keeps it
  /// for this session only.
  Future<void> _keep(ImportReady ready) async {
    final id = ready.info.id;
    if (id == null) return;
    final folder = _store.folder(id);
    final info = await folder.newItem(ready, ref.read(libraryClockProvider)());
    try {
      await folder.writeReady(ready);
      await folder.writeItem(info);
    } on Object {
      // Listed and open for this run; the next start leaves it out.
    }
    // A library item, and the open document (ST-18 plan 3.3).
    await ref
        .read(libraryProvider.notifier)
        .addAndOpen(LibraryItem(ready: ready, info: info));
  }

  ImportState _afterReading(
    ImportInfo info,
    ExtractionResult result,
    int spokenWords,
  ) {
    final v = result.verdict;
    final m = ImportMessage.verdict(v);
    final totals = result.manifest.totals;
    return switch (v.kind) {
      VerdictKind.readable => ImportReady(
        info,
        totals.pages,
        totals.sections,
        m,
        spokenWords,
      ),
      VerdictKind.scanned => ImportProblem(
        info,
        m!,
        textPages: v.textPages,
        sections: totals.sections,
        spokenWords: spokenWords,
      ),
      VerdictKind.empty ||
      VerdictKind.unreadableText => ImportProblem(info, m!),
    };
  }

  /// Cancel while reading: stops; the reader deletes what was read. The
  /// copy is kept for Read again (ST-20 spec 4.3).
  Future<void> cancel() async {
    final s = state;
    if (s is! ImportReading) return;
    _run++;
    _cancel?.cancel();
    state = ImportCancelled(s.info);
  }

  /// Read again, after Cancel: reads the kept copy from the start.
  Future<void> readAgain() async {
    final s = state;
    if (s is! ImportCancelled) return;
    state = ImportChecked(s.info);
    await read();
  }

  /// Try again, after a failure that may not repeat (ST-20 spec 4.4):
  /// reads the kept copy again, with no new pick. If the copy is gone,
  /// "Can't open this file".
  Future<void> tryAgain() async {
    final s = state;
    if (s is! ImportProblem || !s.canTryAgain) return;
    final info = s.info;
    final run = ++_run;
    final source = _store.folder(info.id!).source(info.type!.extension);
    if (!await source.exists()) {
      await _store.delete(info.id!);
      if (run != _run) return;
      state = ImportChecked(
        ImportInfo(name: info.name, sizeBytes: info.sizeBytes, type: info.type),
        ImportMessages.cantOpen,
      );
      return;
    }
    if (run != _run) return;
    state = ImportChecked(info);
    await read();
  }

  /// "Listen to the N pages with text" on a scanned document (ST-07 Q1).
  Future<void> listenToTextPages() async {
    final s = state;
    if (s is! ImportProblem || s.textPages == 0) return;
    // The map and chunks are already written; the picture pages have no text.
    final ready = ImportReady(
      s.info,
      s.textPages,
      s.sections,
      null,
      s.spokenWords,
    );
    state = ready;
    await _keep(ready);
  }

  /// Remove, Back: drops an import that is not Ready yet, with its private
  /// copy. A Ready document stays in the library (ST-18 plan 3.3).
  Future<void> remove() async {
    await _startOver();
    state = const ImportIdle();
  }

  /// Ends any step and deletes the folder of an import that is not Ready
  /// yet. A Ready folder is a library item and is never deleted here
  /// (ST-18 plan 3.3). Returns the new run.
  Future<int> _startOver() async {
    final run = ++_run;
    _cancel?.cancel();
    _cancel = null;
    final id = switch (state) {
      ImportChecked(:final info) ||
      ImportReading(:final info) ||
      ImportCancelled(:final info) ||
      ImportProblem(:final info) => info.id,
      _ => null,
    };
    if (id != null) await _store.delete(id);
    return run;
  }

  Future<ImportState> _checkAndCopy(PickedFile picked) async {
    try {
      final check = quickCheck(picked.path);
      switch (check) {
        case QuickCheckProblem(:final message, :final type):
          return ImportChecked(
            ImportInfo(
              name: picked.name,
              sizeBytes: check.sizeBytes,
              type: type,
            ),
            message,
          );
        case QuickCheckOk(:final type):
          final id = const Uuid().v4();
          try {
            final folder = await _store.create(id);
            await _store.bringIn(
              folder,
              picked.path,
              type.extension,
              move: picked.temporary,
            );
          } on Object {
            await _store.delete(id);
            rethrow;
          }
          return ImportChecked(
            ImportInfo(
              name: picked.name,
              sizeBytes: check.sizeBytes,
              type: type,
              id: id,
            ),
          );
      }
    } on ImportFailure catch (e) {
      return ImportChecked(
        ImportInfo(name: picked.name, sizeBytes: 0),
        e.message,
      );
    } on FileSystemException {
      return ImportChecked(
        ImportInfo(name: picked.name, sizeBytes: 0),
        ImportMessages.cantOpen,
      );
    } finally {
      if (picked.temporary) await _tryDelete(picked.path);
    }
  }

  static Future<void> _tryDelete(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // The system cleans its cache anyway.
    }
  }
}
