// Stand-ins for the picker and the reader (plan 4.6).
import 'dart:collection';

import 'package:shravya/src/import/document_picker.dart';
import 'package:shravya/src/import/document_reader.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:shravya_extract_core/testing.dart';

/// Gives the queued picks in order; null means the picker was closed.
class FakePicker implements DocumentPicker {
  final Queue<PickedFile?> picks = Queue();
  int calls = 0;

  @override
  Future<PickedFile?> pick() async {
    calls++;
    return picks.isEmpty ? null : picks.removeFirst();
  }
}

/// What the next read does.
class FakeRead {
  const FakeRead({this.pages = 3, this.delayMs = 0, this.error, this.verdict});

  final int pages;

  /// Per page, so a test can cancel while it runs.
  final int delayMs;

  /// Fail with this code after the first page.
  final String? error;

  /// The verdict to report; default "readable", every page with text.
  final ExtractionVerdict? verdict;
}

/// Reads with the core's FakeExtractor in this isolate, writing to the real
/// sink, so the import folder fills as in the app.
class FakeReader implements DocumentReader {
  FakeRead next = const FakeRead();
  final reads = <(DocType, ExtractionInput)>[];
  bool closed = false;

  @override
  Future<ExtractionResult> read(
    DocType type,
    ExtractionInput input,
    ExtractionSink sink, {
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    reads.add((type, input));
    final r = next;
    final fake = ExtractionInput(
      path:
          'fake:pages=${r.pages};delayMs=${r.delayMs}'
          '${r.error != null ? ';failAt=2' : ''}',
      fileName: input.fileName,
      documentId: input.documentId,
    );
    try {
      final result = await FakeExtractor().extract(
        fake,
        sink,
        cancel: cancel,
        onProgress: onProgress,
      );
      return _Result(
        result.manifest,
        result.report,
        r.verdict ??
            ExtractionVerdict(VerdictKind.readable, textPages: r.pages),
      );
    } on ExtractionException catch (e) {
      if (r.error != null && e.code == ExtractionErrors.corrupted) {
        throw ExtractionException(r.error!, 'fake');
      }
      rethrow;
    }
  }

  @override
  Future<void> close() async => closed = true;
}

class _Result extends ExtractionResult {
  const _Result(super.manifest, super.report, this._verdict);
  final ExtractionVerdict _verdict;

  @override
  ExtractionVerdict get verdict => _verdict;
}
