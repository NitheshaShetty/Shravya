// Reading a document into a map and text chunks in its import folder
// (spec 4.5, plan 4.3, 4.6).
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:shravya_extract_docx/shravya_extract_docx.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';

import '../preview/listening_time.dart';

import 'import_limits.dart';
import 'import_message.dart';
import 'import_store.dart';
import 'quick_check.dart';

abstract interface class DocumentReader {
  /// Reads [input] as [type] into [sink]. Throws [ExtractionException] on
  /// errors and on cancel.
  Future<ExtractionResult> read(
    DocType type,
    ExtractionInput input,
    ExtractionSink sink, {
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  });

  Future<void> close();
}

/// Created inside the worker isolates, so these must be top level.
Extractor pdfFactory() => const PdfExtractor();
Extractor docxFactory() => const DocxExtractor();
Extractor txtFactory() => const TxtExtractor();

/// The real reader: one background isolate per format, started on first
/// use and kept while the app runs (PDFium loads once).
class ExtractorDocumentReader implements DocumentReader {
  final Map<DocType, IsolateExtractor> _runners = {};

  @override
  Future<ExtractionResult> read(
    DocType type,
    ExtractionInput input,
    ExtractionSink sink, {
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) {
    final runner = _runners.putIfAbsent(
      type,
      () => IsolateExtractor(switch (type) {
        DocType.pdf => pdfFactory,
        DocType.docx => docxFactory,
        DocType.txt => txtFactory,
      }),
    );
    return runner.extract(
      input,
      sink,
      options: ImportLimits.extraction,
      cancel: cancel,
      onProgress: onProgress,
    );
  }

  @override
  Future<void> close() async {
    for (final r in _runners.values) {
      await r.close();
    }
    _runners.clear();
  }
}

/// Writes the output into an import folder. Never throws: a write that
/// fails (phone full) is kept in [failure] and stops the reading through
/// [cancel], because the reader can't take an error from its sink.
class StoreSink implements ExtractionSink {
  StoreSink(this.folder, this.cancel, {this.pastedTitle});

  final ImportFolder folder;
  final CancelToken cancel;

  /// Set for pasted text: the map says `pasted` and uses this title.
  final String? pastedTitle;

  /// Why writing failed, or null.
  ImportFailure? failure;

  /// Words that will be spoken (body blocks), for the listening time
  /// (ST-10 plan 3.2). Counted here so the preview never reads every chunk.
  int spokenWords = 0;

  @override
  Future<void> addChunk(TextChunk chunk) {
    spokenWords += spokenWordsIn(chunk.blocks);
    return _guard(() => folder.writeChunk(chunk));
  }

  @override
  Future<void> complete(Manifest manifest) => _guard(() {
    final json = manifest.toJson();
    if (pastedTitle != null) {
      (json['source'] as Map<String, dynamic>)['format'] = 'pasted';
      json['title'] = pastedTitle;
    }
    return folder.writeManifest(json);
  });

  @override
  Future<void> abort() => _guard(folder.clearOutput, fail: false);

  Future<void> _guard(Future<void> Function() write, {bool fail = true}) async {
    if (failure != null && fail) return;
    try {
      await write();
    } on ImportFailure catch (e) {
      failure ??= e;
      cancel.cancel();
    } on Exception {
      failure ??= const ImportFailure(ImportMessages.cantOpen);
      cancel.cancel();
    }
  }
}
