import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'cancel.dart';
import 'verdict.dart';

/// Turns a document file into an ST-01 document map (spec 4.7).
///
/// Implementations must:
/// - send chunks to [ExtractionSink.addChunk] in order, as soon as each is
///   complete, then call [ExtractionSink.complete] with the manifest;
/// - on any error or cancel, call [ExtractionSink.abort] and throw an
///   [ExtractionException];
/// - call `cancel?.checkpoint()` between pages (and on long pages), so a
///   cancel from another isolate is seen within a second;
/// - never use the network.
abstract interface class Extractor {
  Future<ExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  });
}

/// What to extract.
@immutable
class ExtractionInput {
  const ExtractionInput({
    required this.path,
    required this.fileName,
    required this.documentId,
  });

  /// Local file path.
  final String path;

  /// The name the user sees, for the title fallback and `source.fileName`.
  final String fileName;

  /// UUID v4 chosen by the caller when the document is imported.
  final String documentId;
}

/// Limits and settings.
@immutable
class ExtractionOptions {
  const ExtractionOptions({
    this.maxBytes = 50 * 1024 * 1024,
    this.maxPages = 2000,
    this.chunkPages = 20,
    this.validateOutput = false,
  });

  /// Larger files fail with `pdf.tooLarge` (PRD 8.2).
  final int maxBytes;

  /// Documents with more pages fail with `pdf.tooLarge`.
  final int maxPages;

  /// Pages per text chunk (ST-01 plan 3.1).
  final int chunkPages;

  /// Run ST-01 validation on the output and fail loudly on any error.
  /// On in tests and debug builds, off in release (plan 4.1).
  final bool validateOutput;
}

/// Receives the output. Owned by the caller, who decides where it is stored.
abstract interface class ExtractionSink {
  /// Called once per chunk, in chunk order, as soon as the chunk is complete.
  Future<void> addChunk(TextChunk chunk);

  /// The last call on success. The map is only valid after this.
  Future<void> complete(Manifest manifest);

  /// Called on error or cancel. Discard everything received so far.
  Future<void> abort();
}

/// Progress, reported once per page.
@immutable
class ExtractionProgress {
  const ExtractionProgress(this.page, this.pageCount);

  /// Pages finished so far.
  final int page;
  final int pageCount;

  @override
  String toString() => 'page $page of $pageCount';
}

/// What the extractor found, beyond the map itself.
@immutable
class ExtractionReport {
  const ExtractionReport({
    required this.unmappedChars,
    required this.pagesWithoutText,
    required this.elapsed,
    this.readableWords = 0,
    this.readableChars = 0,
    this.pictures = 0,
  });

  /// Characters dropped because they had no Unicode mapping (spec 4.3).
  final int unmappedChars;

  /// Pages with `hasText: false`.
  final int pagesWithoutText;

  /// Words and characters of readable text: blocks with role body or
  /// reference (ST-07 spec 3).
  final int readableWords;
  final int readableChars;

  /// Pictures found (DOCX: all; PDF: on pages without readable text; TXT:
  /// none). See [assess] for how this and the page content give a verdict.
  final int pictures;

  /// Wall-clock time for the whole extraction.
  final Duration elapsed;
}

/// A finished extraction.
@immutable
class ExtractionResult {
  const ExtractionResult(this.manifest, this.report);
  final Manifest manifest;
  final ExtractionReport report;

  /// Readable, empty, scanned or unreadable text (ST-07 spec 4.1).
  ExtractionVerdict get verdict => assess(manifest, report);
}

/// Error codes (ST-02, ST-03 and ST-04 spec 7). ST-07 turns them into messages
/// for the user.
abstract final class ExtractionErrors {
  static const encrypted = 'pdf.encrypted';
  static const corrupted = 'pdf.corrupted';
  static const unsupported = 'pdf.unsupported';
  static const tooLarge = 'pdf.tooLarge';
  static const cancelled = 'extract.cancelled';

  /// DOCX errors (ST-03 spec 7).
  static const docxEncrypted = 'docx.encrypted';
  static const docxCorrupted = 'docx.corrupted';
  static const docxUnsupported = 'docx.unsupported';
  static const docxTooLarge = 'docx.tooLarge';

  /// An old Word file (.doc), not .docx (ST-07 spec Q3).
  static const docxLegacyDoc = 'docx.legacyDoc';

  /// TXT errors (ST-04 spec 7).
  static const txtEncoding = 'txt.encoding';
  static const txtUnsupported = 'txt.unsupported';
  static const txtTooLarge = 'txt.tooLarge';

  /// A bug or an unexpected failure inside the extractor, not the file's
  /// fault. Not part of spec 7; reported so it is never silent.
  static const internal = 'extract.internal';

  /// Every code, for the message table and the broken-file tests (ST-07).
  static const all = [
    encrypted,
    corrupted,
    unsupported,
    tooLarge,
    cancelled,
    docxEncrypted,
    docxCorrupted,
    docxUnsupported,
    docxTooLarge,
    docxLegacyDoc,
    txtEncoding,
    txtUnsupported,
    txtTooLarge,
    internal,
  ];
}

/// Why an extraction failed.
class ExtractionException implements Exception {
  const ExtractionException(this.code, this.detail);

  /// One of [ExtractionErrors].
  final String code;

  /// Technical detail for logs. Not shown to users as is.
  final String detail;

  @override
  String toString() => 'ExtractionException($code): $detail';
}
