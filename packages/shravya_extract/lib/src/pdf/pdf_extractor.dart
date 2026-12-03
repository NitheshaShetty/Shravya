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
const pdfExtractorVersion = '0.11.0';

/// Font facts for one block, kept outside the ST-01 map for ST-05 (D7).
@immutable
class BlockStyle {
  const BlockStyle(
    this.fontSize,
    this.fontWeight, {
    required this.headingLike,
    this.margin,
  });
  final double fontSize;
  final int fontWeight;
  final bool headingLike;

  /// `top` or `bottom` when the block is in the page's top or bottom 8%
  /// (where headers and footers sit, ST-06), else null.
  final String? margin;
}

/// A finished PDF extraction: the result plus the per-block style record.
class PdfExtractionResult extends ExtractionResult {
  const PdfExtractionResult(
    super.manifest,
    super.report,
    this.blockStyles, {
    required this.sectionSource,
    required this.sectionsFailed,
  });

  /// Block ID to font facts, for heading detection in ST-05.
  final Map<String, BlockStyle> blockStyles;

  /// `outline`, `detected` or `none` (ST-05 plan 4.7).
  final SectionSource sectionSource;

  /// Section marking stopped on an unexpected error (ST-05 spec 7). The
  /// sections already sent stay; the map is still valid.
  final bool sectionsFailed;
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

      // Sections (ST-05): the outline when usable, else heading detection,
      // learned on the pages pending before the first chunk is sent.
      final marks = _SectionMarks(
        OutlineMarker(reader.outline(), n),
        options.chunkPages,
      );
      final roles = _Roles(options.chunkPages, marks);
      List<StyledBlock>? prevFacts;
      var picturePages = 0;
      for (var i = 0; i < n; i++) {
        await cancel?.checkpoint();
        final page = reader.page(i);
        final filtered = filterChars(page);
        unmapped += filtered.unmapped;
        final blocks = <PendingBlock<BlockStyle>>[];
        final facts = <StyledBlock>[];
        for (final b in layoutPage(page, filtered.chars)) {
          final t = normalizeBlockText(b.text);
          unmapped += t.unmapped;
          if (t.text.isEmpty) continue;
          facts.add(
            StyledBlock(
              text: t.text,
              kind: b.kind,
              fontSize: b.fontSize,
              fontWeight: b.fontWeight,
              lines: b.lines.length,
              top: b.box.top,
              bottom: b.box.bottom,
              pageHeight: page.height,
            ),
          );
          blocks.add(
            PendingBlock(
              b.kind,
              t.text,
              extra: BlockStyle(
                b.fontSize,
                b.fontWeight,
                headingLike: b.headingLike,
                margin: switch (marginTop(facts.last)) {
                  true => 'top',
                  false => 'bottom',
                  null => null,
                },
              ),
            ),
          );
        }
        final prev = run.lastPending;
        // A word split over the page break moves back to the page where it
        // starts (ST-06 spec 4.4), before `continues` is decided. Margin
        // blocks (headers, footers, page numbers) are passed over.
        if (prev != null && prevFacts != null) {
          final a = _lastBodyIndex(prevFacts);
          final c = _firstBodyIndex(facts);
          if (a != null && c != null) {
            final joined = joinAcrossPages(prev.blocks[a].text, blocks[c].text);
            if (joined != null) {
              prev.blocks[a].text = joined.$1;
              if (joined.$2.isEmpty) {
                blocks.removeAt(c);
                facts.removeAt(c);
              } else {
                blocks[c].text = joined.$2;
              }
            }
          }
        }
        // Now that this page is known, decide `continues` for the one before.
        if (prev != null) {
          final at = continuationMarks([
            [for (final b in prev.blocks) b.text],
            [for (final b in blocks) b.text],
          ]).first;
          if (at != null) prev.blocks[at].continues = true;
        }
        marks.page(i, blocks, facts);
        // Roles for the chunk about to be sent (ST-06 plan 4.2): judged
        // together, just before its last page's successor is added.
        roles.beforePage(i);
        roles.add(i, blocks, facts);
        prevFacts = facts;
        if (page.pictures) picturePages++;
        run.addPage(
          label: reader.pageLabel(i),
          blocks: blocks,
          pictures: page.pictures,
        );
        await run.flush();
        onProgress?.call(ExtractionProgress(i + 1, n));
      }
      marks.finish();
      roles.finish();
      await run.flush(end: true);

      final manifest = Manifest(
        schemaVersion: mapSchemaVersion,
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
      return PdfExtractionResult(
        manifest,
        run.report(
          unmappedChars: unmapped,
          pictures: picturePages,
          elapsed: sw.elapsed,
        ),
        styles,
        sectionSource: run.sections.isEmpty ? SectionSource.none : marks.source,
        sectionsFailed: marks.failed,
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

/// Puts section marks on each page's blocks (ST-05 plan 4.3, 4.4): from the
/// outline when it is usable, else from heading detection. Detection waits
/// for the first [learnPages] pages, which are still pending in the
/// ChunkAssembler until the next page is added, then marks them and every
/// later page as it comes. An unexpected error stops marking (spec 7).
class _SectionMarks {
  _SectionMarks(this.outline, this.learnPages)
    : detector = outline.usable ? null : HeadingDetector();

  final OutlineMarker outline;
  final HeadingDetector? detector;
  final int learnPages;
  bool failed = false;

  final List<List<PendingBlock<BlockStyle>>> _heldBlocks = [];
  final List<List<StyledBlock>> _heldFacts = [];

  SectionSource get source =>
      detector == null ? SectionSource.outline : SectionSource.detected;

  void page(
    int index,
    List<PendingBlock<BlockStyle>> blocks,
    List<StyledBlock> facts,
  ) {
    if (failed) return;
    try {
      final d = detector;
      if (d == null) {
        final m = outline.marksFor(
          index,
          [for (final f in facts) f.text],
          margin: [for (final f in facts) marginTop(f) != null],
        );
        _apply(blocks, m, outline.headings);
      } else if (!d.learned) {
        _heldBlocks.add(blocks);
        _heldFacts.add(facts);
        if (_heldFacts.length >= learnPages) _learn(d);
      } else {
        _apply(blocks, d.marksFor(facts), null);
      }
    } catch (_) {
      failed = true;
    }
  }

  /// At the end: a document shorter than the learning window.
  void finish() {
    final d = detector;
    if (failed || d == null || d.learned) return;
    try {
      _learn(d);
    } catch (_) {
      failed = true;
    }
  }

  void _learn(HeadingDetector d) {
    d.learn(_heldFacts);
    for (var k = 0; k < _heldFacts.length; k++) {
      _apply(_heldBlocks[k], d.marksFor(_heldFacts[k], learning: true), null);
    }
    _heldBlocks.clear();
    _heldFacts.clear();
  }

  /// Detected headings always become `heading` blocks; outline marks only
  /// where the block matched the entry's title ([headings]).
  void _apply(
    List<PendingBlock<BlockStyle>> blocks,
    List<SectionStart?> marks,
    List<bool>? headings,
  ) {
    for (var j = 0; j < blocks.length && j < marks.length; j++) {
      final m = marks[j];
      if (m == null) continue;
      blocks[j].startsSection = m;
      if (headings == null || headings[j]) blocks[j].kind = BlockKind.heading;
    }
  }
}

/// Headers, footers and page numbers (ST-06 plan 4.2). Holds the pages of
/// the chunk being built; when the first page of the next chunk comes (or
/// at the end), classifies them together, while they are still pending.
/// A block ST-05 marked as a section heading stays body, except a detected
/// heading that is a repeating footer or page number (slide footers, F1):
/// then the footer wins and the mark is dropped.
class _Roles {
  _Roles(this.chunkPages, this.marks);

  final int chunkPages;
  final _SectionMarks marks;
  final MarginClassifier _classifier = MarginClassifier();
  final List<(int, List<PendingBlock<BlockStyle>>, List<StyledBlock>)> _held =
      [];

  /// Called before page [index] (0-based) is added.
  void beforePage(int index) {
    if (index > 0 && index % chunkPages == 0) _apply();
  }

  void add(
    int index,
    List<PendingBlock<BlockStyle>> blocks,
    List<StyledBlock> facts,
  ) => _held.add((index, blocks, facts));

  void finish() => _apply();

  void _apply() {
    if (_held.isEmpty) return;
    final roles = _classifier.classify([
      for (final (index, _, facts) in _held) (index: index, blocks: facts),
    ]);
    for (var p = 0; p < _held.length; p++) {
      final blocks = _held[p].$2;
      for (var j = 0; j < blocks.length && j < roles[p].length; j++) {
        final role = roles[p][j];
        final b = blocks[j];
        if (b.startsSection != null) {
          final foot = role == BlockRole.footer || role == BlockRole.pageNumber;
          if (!foot || marks.source != SectionSource.detected) continue;
          b.startsSection = null;
          b.kind = BlockKind.paragraph;
        }
        b.role = role;
      }
    }
    _held.clear();
  }
}

/// The last block of a page that is not in a margin, or null.
int? _lastBodyIndex(List<StyledBlock> facts) {
  for (var i = facts.length - 1; i >= 0; i--) {
    if (marginTop(facts[i]) == null) return i;
  }
  return null;
}

/// The first block of a page that is not in a margin, or null.
int? _firstBodyIndex(List<StyledBlock> facts) {
  for (var i = 0; i < facts.length; i++) {
    if (marginTop(facts[i]) == null) return i;
  }
  return null;
}
