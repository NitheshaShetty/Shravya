import 'dart:io';

import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'decoders.dart';
import 'paragraphs.dart';
import 'probe.dart';
import 'virtual_paginator.dart';

/// Name and version recorded in every manifest (spec 4.4). Bump the version
/// whenever extraction output changes, so stored maps can be regenerated.
const txtExtractorName = 'shravya-txt';
const txtExtractorVersion = '0.3.0';

/// A finished TXT extraction: the result plus facts kept outside the map.
class TxtExtractionResult extends ExtractionResult {
  const TxtExtractionResult(
    super.manifest,
    super.report, {
    required this.encoding,
    required this.hadBom,
    required this.mode,
    required this.droppedControls,
    required this.sectionSource,
  });

  /// The encoding the file was read in (spec 4.1).
  final TxtEncoding encoding;

  /// The file started with a byte order mark.
  final bool hadBom;

  /// How paragraphs were found (spec 4.2).
  final ParagraphMode mode;

  /// Control characters dropped from the text (spec 4.1).
  final int droppedControls;

  /// `chapterLines` when chapter lines gave sections, else `none` (ST-05).
  final SectionSource sectionSource;
}

/// Extracts a plain text file on the device (ST-04).
///
/// Reads the file twice in 64 KB pieces, never whole: pass 1 decides the
/// encoding and the paragraph mode, pass 2 decodes the text and makes
/// virtual pages of about 400 words, sending 20-page chunks as they are
/// ready (plan 1).
@immutable
class TxtExtractor implements Extractor {
  const TxtExtractor({this.clock, this.pages = const VirtualPageSettings()});

  /// Time source for `createdAt`; defaults to now. Tests pass a fixed clock.
  final DateTime Function()? clock;

  /// Virtual page size (spec 4.3, Q5).
  final VirtualPageSettings pages;

  @override
  Future<TxtExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final size = File(input.path).lengthSync();
      if (size > options.maxBytes) {
        throw ExtractionException(
          ExtractionErrors.txtTooLarge,
          'The file is $size bytes; the limit is ${options.maxBytes}.',
        );
      }
      final fingerprint = await fingerprintFile(input.path);
      await cancel?.checkpoint();

      final probe = await probeFile(input.path, cancel: cancel);
      final run = ChunkAssembler<void>(
        input: input,
        options: options,
        sink: sink,
      );
      final paginator = VirtualPaginator(pages, probe.mode, (blocks) {
        if (run.pageCount >= options.maxPages) {
          throw ExtractionException(
            ExtractionErrors.txtTooLarge,
            'More than ${options.maxPages} pages.',
          );
        }
        run.addPage(blocks: blocks);
      });
      final reader = ParagraphReader(probe.mode, paginator.add);

      var reported = 0;
      void progress(int read, {bool end = false}) {
        final n = run.pageCount;
        if (n <= reported && !end) return;
        reported = n;
        // Until the end, the total is an estimate: pages so far scaled by
        // the share of the file read (plan 4.7).
        final total = end || read == 0 ? n : _max(n, (n * size / read).ceil());
        onProgress?.call(ExtractionProgress(n, total));
      }

      await readLines(
        input.path,
        probe,
        reader.addLine,
        cancel: cancel,
        onBytes: (read) async {
          await run.flush();
          progress(read);
        },
      );
      reader.close();
      paginator.finish();
      await cancel?.checkpoint();
      await run.flush(end: true);
      progress(size, end: true);

      final n = run.pageCount;
      final manifest = Manifest(
        schemaVersion: '1.0',
        documentId: input.documentId,
        fingerprint: fingerprint,
        source: SourceInfo(
          fileName: input.fileName,
          format: SourceFormat.txt,
          sizeBytes: size,
        ),
        title: pickTitle(null, input.fileName),
        language: detectLanguage(run.languageSample.toString()),
        extractor: const ExtractorInfo(
          name: txtExtractorName,
          version: txtExtractorVersion,
        ),
        createdAt: manifestTimestamp((clock ?? DateTime.now)().toUtc()),
        pageKind: PageKind.virtual,
        chunkPages: options.chunkPages,
        totals: Totals(
          pages: n,
          sections: run.sections.length,
          words: run.words,
        ),
        hasSections: run.sections.isNotEmpty,
        pages: run.pageInfos,
        sections: run.sections,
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
      return TxtExtractionResult(
        manifest,
        ExtractionReport(
          unmappedChars: paginator.unmapped,
          pagesWithoutText: run.pageInfos.where((p) => !p.hasText).length,
          likelyScanned: false,
          elapsed: sw.elapsed,
        ),
        encoding: probe.encoding,
        hadBom: probe.bomLength > 0,
        mode: probe.mode,
        droppedControls: reader.droppedControls,
        sectionSource: run.sections.isEmpty
            ? SectionSource.none
            : SectionSource.chapterLines,
      );
    } on ExtractionException {
      await sink.abort();
      rethrow;
    } catch (e, st) {
      await sink.abort();
      throw ExtractionException(ExtractionErrors.internal, '$e\n$st');
    }
  }
}

int _max(int a, int b) => a > b ? a : b;
