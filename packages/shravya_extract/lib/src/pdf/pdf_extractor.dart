import 'dart:io';

import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'char_filter.dart';
import 'layout/continues.dart';
import 'layout/page_layout.dart';
import 'pdf_open.dart';
import 'pdfium_reader.dart';

/// Name and version recorded in every manifest (spec 4.5). Bump the version
/// whenever extraction output changes, so stored maps can be regenerated.
const pdfExtractorName = 'shravya-pdf';
const pdfExtractorVersion = '0.8.0';

/// Font facts for one block, kept outside the ST-01 map for ST-05 (D7).
@immutable
class BlockStyle {
  const BlockStyle(this.fontSize, this.fontWeight, {required this.headingLike});
  final double fontSize;
  final int fontWeight;
  final bool headingLike;
}

/// A finished PDF extraction: the result plus the per-block style record.
class PdfExtractionResult extends ExtractionResult {
  const PdfExtractionResult(super.manifest, super.report, this.blockStyles);

  /// Block ID to font facts, for heading detection in ST-05.
  final Map<String, BlockStyle> blockStyles;
}

/// Extracts a PDF on the device with PDFium (ST-02).
///
/// Pages are read one at a time and closed straight away. A chunk is sent as
/// soon as its pages are done and the page after it has been read (needed to
/// decide `continues` on the chunk's last page).
class PdfExtractor implements Extractor {
  const PdfExtractor({this.clock});

  /// Time source for `createdAt`; defaults to now. Tests pass a fixed clock.
  final DateTime Function()? clock;

  @override
  Future<PdfExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    PdfiumReader? reader;
    try {
      // Size is checked before hashing or opening (spec 7).
      final size = File(input.path).existsSync()
          ? File(input.path).lengthSync()
          : 0;
      if (size > options.maxBytes) {
        throw ExtractionException(
          ExtractionErrors.tooLarge,
          'File is $size bytes; the limit is ${options.maxBytes}.',
        );
      }
      reader = openForExtraction(input.path, options);
      final fingerprint = await fingerprintFile(input.path);
      await cancel?.checkpoint();

      final n = reader.pageCount;
      final styles = <String, BlockStyle>{};
      final run = ChunkAssembler<BlockStyle>(
        input: input,
        options: options,
        sink: sink,
        onBlock: (id, style) => styles[id] = style!,
      );
      var unmapped = 0;
      for (var i = 0; i < n; i++) {
        await cancel?.checkpoint();
        final page = reader.page(i);
        final filtered = filterChars(page);
        unmapped += filtered.unmapped;
        final blocks = <PendingBlock<BlockStyle>>[];
        for (final b in layoutPage(page, filtered.chars)) {
          final t = normalizeBlockText(b.text);
          unmapped += t.unmapped;
          if (t.text.isEmpty) continue;
          blocks.add(
            PendingBlock(
              b.kind,
              t.text,
              extra: BlockStyle(
                b.fontSize,
                b.fontWeight,
                headingLike: b.headingLike,
              ),
            ),
          );
        }
        // Now that this page is known, decide `continues` for the one before.
        final prev = run.lastPending;
        if (prev != null) {
          final at = continuationMarks([
            [for (final b in prev.blocks) b.text],
            [for (final b in blocks) b.text],
          ]).first;
          if (at != null) prev.blocks[at].continues = true;
        }
        run.addPage(label: reader.pageLabel(i), blocks: blocks);
        await run.flush();
        onProgress?.call(ExtractionProgress(i + 1, n));
      }
      await run.flush(end: true);

      final manifest = Manifest(
        schemaVersion: '1.0',
        documentId: input.documentId,
        fingerprint: fingerprint,
        source: SourceInfo(
          fileName: input.fileName,
          format: SourceFormat.pdf,
          sizeBytes: size,
        ),
        title: pickTitle(reader.metaText('Title'), input.fileName),
        language: detectLanguage(run.languageSample.toString()),
        extractor: const ExtractorInfo(
          name: pdfExtractorName,
          version: pdfExtractorVersion,
        ),
        createdAt: manifestTimestamp((clock ?? DateTime.now)().toUtc()),
        pageKind: PageKind.pdf,
        chunkPages: options.chunkPages,
        totals: Totals(pages: n, sections: 0, words: run.words),
        hasSections: false,
        pages: run.pageInfos,
        sections: const [],
      );

      if (options.validateOutput) {
        final errors = [
          ...validateStructure(ContractKind.manifest, manifest.toJson()),
          ...validateDocument(manifest, run.sentChunks),
        ];
        if (errors.isNotEmpty) {
          throw ExtractionException(
            ExtractionErrors.internal,
            'Output failed ST-01 validation: ${errors.take(5).join('; ')}',
          );
        }
      }

      await sink.complete(manifest);
      final withoutText = run.pageInfos.where((p) => !p.hasText).length;
      return PdfExtractionResult(
        manifest,
        ExtractionReport(
          unmappedChars: unmapped,
          pagesWithoutText: withoutText,
          likelyScanned: withoutText >= 0.8 * n,
          elapsed: sw.elapsed,
        ),
        styles,
      );
    } on ExtractionException {
      await sink.abort();
      rethrow;
    } catch (e, st) {
      await sink.abort();
      throw ExtractionException(ExtractionErrors.internal, '$e\n$st');
    } finally {
      reader?.close();
    }
  }
}
