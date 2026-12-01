import 'dart:io';

import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../cancel.dart';
import '../extractor.dart';
import '../fingerprint.dart';
import '../text/language.dart';
import '../text/normalize.dart';
import 'char_filter.dart';
import 'layout/continues.dart';
import 'layout/model.dart';
import 'layout/page_layout.dart';
import 'pdf_open.dart';
import 'pdfium_reader.dart';

/// Name and version recorded in every manifest (spec 4.5). Bump the version
/// whenever extraction output changes, so stored maps can be regenerated.
const pdfExtractorName = 'shravya-pdf';
const pdfExtractorVersion = '0.6.0';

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
      final run = _Run(input, options, sink, n);
      for (var i = 0; i < n; i++) {
        await cancel?.checkpoint();
        final page = reader.page(i);
        final filtered = filterChars(page);
        run.addPage(
          label: reader.pageLabel(i),
          blocks: layoutPage(page, filtered.chars),
          unmapped: filtered.unmapped,
        );
        await run.flushReady(lastPageRead: i + 1);
        onProgress?.call(ExtractionProgress(i + 1, n));
      }
      await run.flushReady(lastPageRead: n, end: true);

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
        createdAt: _timestamp((clock ?? DateTime.now)().toUtc()),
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
          unmappedChars: run.unmapped,
          pagesWithoutText: withoutText,
          likelyScanned: withoutText >= 0.8 * n,
          elapsed: sw.elapsed,
        ),
        run.styles,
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

/// The metadata title when it is meaningful, else the file name without its
/// extension (spec 4.5).
String pickTitle(String? meta, String fileName) {
  final t = meta?.trim() ?? '';
  final lower = t.toLowerCase();
  final useless =
      t.isEmpty ||
      lower == 'untitled' ||
      lower.startsWith('untitled') ||
      lower.startsWith('microsoft word - ') ||
      lower.startsWith('microsoft powerpoint - ');
  if (!useless) return t;
  final dot = fileName.lastIndexOf('.');
  final base = dot > 0 ? fileName.substring(0, dot) : fileName;
  return base.isEmpty ? fileName : base;
}

String _timestamp(DateTime utc) =>
    '${utc.toIso8601String().split('.').first.replaceAll('Z', '')}Z';

/// One page after layout and normalisation.
class _Page {
  _Page(this.n, this.label, this.blocks, this.texts);
  final int n;
  final String? label;
  final List<LayoutBlock> blocks;
  final List<String> texts;
  int? continuesAt;
}

/// State for one extraction: pages waiting to be sent, totals and styles.
class _Run {
  _Run(this.input, this.options, this.sink, this.pageCount);

  final ExtractionInput input;
  final ExtractionOptions options;
  final ExtractionSink sink;
  final int pageCount;

  final List<_Page> _pending = [];
  final List<PageInfo> pageInfos = [];
  final List<TextChunk> sentChunks = [];
  final Map<String, BlockStyle> styles = {};
  final StringBuffer languageSample = StringBuffer();
  int unmapped = 0;
  int words = 0;
  int _nextChunk = 1;

  void addPage({
    required String? label,
    required List<LayoutBlock> blocks,
    required int unmapped,
  }) {
    final n = pageInfos.length + 1;
    final kept = <LayoutBlock>[];
    final texts = <String>[];
    for (final b in blocks) {
      final t = normalizeBlockText(b.text);
      this.unmapped += t.unmapped;
      if (t.text.isEmpty) continue;
      kept.add(b);
      texts.add(t.text);
      words += t.text.split(' ').length;
      if (languageSample.length < 5000) languageSample.write('${t.text} ');
    }
    this.unmapped += unmapped;
    pageInfos.add(
      PageInfo(
        n: n,
        label: label,
        hasText: kept.isNotEmpty,
        blockCount: kept.length,
      ),
    );
    final page = _Page(n, label, kept, texts);
    // Now that this page is known, decide `continues` for the page before it.
    if (_pending.isNotEmpty) {
      final prev = _pending.last;
      prev.continuesAt = continuationMarks([prev.texts, page.texts]).first;
    }
    _pending.add(page);
  }

  /// Sends every chunk whose pages are all read, and whose last page's
  /// `continues` is decided (the next page has been read, or [end]).
  Future<void> flushReady({required int lastPageRead, bool end = false}) async {
    while (_pending.isNotEmpty) {
      final first = (_nextChunk - 1) * options.chunkPages + 1;
      final last = (_nextChunk * options.chunkPages).clamp(1, pageCount);
      final ready = end || lastPageRead > last;
      if (!ready || _pending.last.n < last) return;
      final pages = _pending.where((p) => p.n <= last).toList();
      _pending.removeWhere((p) => p.n <= last);
      final chunk = TextChunk(
        schemaVersion: '1.0',
        documentId: input.documentId,
        chunk: _nextChunk,
        firstPage: first,
        lastPage: last,
        blocks: [
          for (final p in pages)
            for (var i = 0; i < p.blocks.length; i++) _block(p, i),
        ],
      );
      if (options.validateOutput) sentChunks.add(chunk);
      await sink.addChunk(chunk);
      _nextChunk++;
      if (pages.last.n >= pageCount) return;
    }
  }

  Block _block(_Page p, int i) {
    final id = 'p${p.n}-b${i + 1}';
    final lb = p.blocks[i];
    styles[id] = BlockStyle(
      lb.fontSize,
      lb.fontWeight,
      headingLike: lb.headingLike,
    );
    return Block(
      id: id,
      kind: lb.kind,
      text: p.texts[i],
      page: p.n,
      section: null,
      role: BlockRole.body,
      continues: p.continuesAt == i,
    );
  }
}
