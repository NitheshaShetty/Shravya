import 'dart:io';

import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:xml/xml.dart';

import 'blocks.dart';
import 'body_reader.dart';
import 'layout_model.dart';
import 'numbering.dart';
import 'package_reader.dart';
import 'paginator.dart';
import 'section_props.dart';
import 'styles.dart';

/// Name and version recorded in every manifest (spec 4.5). Bump the version
/// whenever extraction output changes, so stored maps can be regenerated.
const docxExtractorName = 'shravya-docx';
const docxExtractorVersion = '0.3.0';

/// Word's marks are checked against Word's saved page count only up to this
/// many saved pages: the check lays the file out twice, and longer files
/// would push the first chunk past its 2 s budget on the reference phone.
const wordLayoutCheckMaxPages = 300;

/// A finished DOCX extraction: the result plus facts kept outside the map.
class DocxExtractionResult extends ExtractionResult {
  const DocxExtractionResult(
    super.manifest,
    super.report, {
    required this.headingLevels,
    required this.counts,
    required this.usedWordLayout,
    required this.sectionSource,
  });

  /// Block ID to heading level (0 Title, 1 to 9 Heading 1 to 9), for ST-05.
  final Map<String, int> headingLevels;

  /// Footnotes, endnotes, comments, equations and images (not read).
  final BodyCounts counts;

  /// True when pages follow Word's last layout; false when estimated.
  final bool usedWordLayout;

  /// `styles` when Heading 1 to 3 gave sections, else `none` (ST-05).
  final SectionSource sectionSource;
}

/// Extracts a Word document on the device (ST-03).
///
/// Reads only the text parts, walks the body as a stream of XML events, and
/// sends 20-page chunks as soon as their pages are known. Pages are
/// approximate (spec 4.3).
@immutable
class DocxExtractor implements Extractor {
  const DocxExtractor({
    this.clock,
    this.paginationMode = PaginationMode.auto,
    this.tuning = const LayoutTuning(),
    this.limits = const ExpansionLimits(),
  });

  /// Time source for `createdAt`; defaults to now. Tests pass a fixed clock.
  final DateTime Function()? clock;
  final PaginationMode paginationMode;
  final LayoutTuning tuning;
  final ExpansionLimits limits;

  @override
  Future<DocxExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    DocxPackage? pkg;
    try {
      pkg = DocxPackage.open(
        input.path,
        maxBytes: options.maxBytes,
        limits: limits,
      );
      final size = File(input.path).lengthSync();
      final fingerprint = await fingerprintFile(input.path);
      await cancel?.checkpoint();

      final dir = pkg.wordDir;
      final styles = StyleSheet.parse(pkg.readText('${dir}styles.xml'));
      final numbering = Numbering.parse(pkg.readText('${dir}numbering.xml'));
      final core = _Props.parse(pkg.readText('docProps/core.xml'));
      final app = _Props.parse(pkg.readText('docProps/app.xml'));
      final main = pkg.readText(pkg.mainPart)!;
      await cancel?.checkpoint();

      final appPages = int.tryParse(app['Pages'] ?? '');
      var useRendered = _useWordLayout(main, app);
      // Word's marks can contradict Word's own page count (a file with long
      // table rows gave 28 pages from its marks against a saved count of
      // 20, and Word shows 20). Lay the file out once from the marks,
      // sending nothing, and estimate instead when the two disagree by more
      // than 10% and more than 1 page (H3, decided 2026-12-02). Only up to
      // [wordLayoutCheckMaxPages], so the first chunk stays within budget.
      if (useRendered &&
          appPages != null &&
          appPages > 1 &&
          appPages <= wordLayoutCheckMaxPages) {
        final laidOut = await _pagesFromMarks(main, styles, numbering, cancel);
        final off = (laidOut - appPages).abs();
        if (off > 1 && off > 0.10 * appPages) useRendered = false;
      }
      final counts = BodyCounts();
      final levels = <String, int>{};
      final run = ChunkAssembler<int>(
        input: input,
        options: options,
        sink: sink,
        onBlock: (id, level) {
          if (level != null) levels[id] = level;
        },
      );
      final paginator = Paginator(
        useRendered: useRendered,
        sections: scanSections(main),
        model: LayoutModel(tuning),
        onPage: (blocks) => run.addPage(blocks: blocks),
      );
      final builder = BlockBuilder(styles, numbering);
      final appWords = int.tryParse(app['Words'] ?? '');
      final expected =
          appPages ?? (appWords == null ? null : (appWords / 500).ceil());
      String? firstTitle;
      var items = 0;
      var reported = 0;

      Future<void> afterItem({bool end = false}) async {
        if (run.pageCount > options.maxPages) {
          throw ExtractionException(
            ExtractionErrors.docxTooLarge,
            'More than ${options.maxPages} pages.',
          );
        }
        await run.flush(end: end);
        final n = run.pageCount;
        if (n > reported) {
          reported = n;
          final total = end ? n : _max(expected ?? n, n);
          onProgress?.call(ExtractionProgress(n, total));
        }
      }

      for (final item in readBody(main, counts)) {
        for (final e in builder.events(item)) {
          if (firstTitle == null &&
              e is DocBlock &&
              e.headingLevel == 0 &&
              !e.isEmpty) {
            firstTitle = e.text;
          }
          paginator.add(e);
        }
        if (++items % 50 == 0) await cancel?.checkpoint();
        await afterItem();
      }
      paginator.finish();
      await cancel?.checkpoint();
      await afterItem(end: true);

      final n = run.pageCount;
      final language = _language(run.languageSample.toString(), main);
      // Metadata title if meaningful, else the first Title paragraph, else
      // the file name (spec 4.5). pickTitle gives '' for a useless title
      // when passed no file name.
      final metaTitle = pickTitle(core['title'], '');
      final title = metaTitle.isNotEmpty
          ? metaTitle
          : (firstTitle ?? pickTitle(null, input.fileName));

      final manifest = Manifest(
        schemaVersion: '1.0',
        documentId: input.documentId,
        fingerprint: fingerprint,
        source: SourceInfo(
          fileName: input.fileName,
          format: SourceFormat.docx,
          sizeBytes: size,
        ),
        title: title,
        language: language,
        extractor: const ExtractorInfo(
          name: docxExtractorName,
          version: docxExtractorVersion,
        ),
        createdAt: manifestTimestamp((clock ?? DateTime.now)().toUtc()),
        pageKind: PageKind.approximate,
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
      final withoutText = run.pageInfos.where((p) => !p.hasText).length;
      return DocxExtractionResult(
        manifest,
        ExtractionReport(
          unmappedChars: builder.unmapped,
          pagesWithoutText: withoutText,
          likelyScanned: counts.images > 0 && run.words < 20,
          elapsed: sw.elapsed,
        ),
        headingLevels: levels,
        counts: counts,
        usedWordLayout: useRendered,
        sectionSource: run.sections.isEmpty
            ? SectionSource.none
            : SectionSource.styles,
      );
    } on ExtractionException {
      await sink.abort();
      rethrow;
    } on XmlException catch (e) {
      await sink.abort();
      throw ExtractionException(
        ExtractionErrors.docxCorrupted,
        'Invalid XML: $e',
      );
    } catch (e, st) {
      await sink.abort();
      throw ExtractionException(ExtractionErrors.internal, '$e\n$st');
    } finally {
      pkg?.close();
    }
  }

  /// The number of pages Word's marks and explicit breaks give, from a dry
  /// run of the same reading and paging, with nothing sent.
  Future<int> _pagesFromMarks(
    String main,
    StyleSheet styles,
    Numbering numbering,
    CancelToken? cancel,
  ) async {
    var pages = 0;
    final paginator = Paginator(
      useRendered: true,
      sections: scanSections(main),
      model: LayoutModel(tuning),
      onPage: (_) => pages++,
    );
    final builder = BlockBuilder(styles, numbering);
    var items = 0;
    for (final item in readBody(main, BodyCounts())) {
      for (final e in builder.events(item)) {
        paginator.add(e);
      }
      if (++items % 50 == 0) await cancel?.checkpoint();
    }
    paginator.finish();
    return pages;
  }

  /// Whether to follow Word's last layout (plan 4.4). Only in auto mode,
  /// and only when the record looks current: Word's rendered breaks plus
  /// explicit breaks cover at least half of the page count Word saved in
  /// app.xml (an out-of-date record can have far fewer), there is no more
  /// than about one rendered break per 40 words, and the saved page count
  /// itself is plausible (at most about 1,000 words a page). A single-page Word
  /// document has no rendered breaks, and counts as Word layout too.
  bool _useWordLayout(String main, Map<String, String> app) {
    if (paginationMode == PaginationMode.estimateOnly) return false;
    final rendered = _count(main, '<w:lastRenderedPageBreak');
    final pages = int.tryParse(app['Pages'] ?? '');
    final words = int.tryParse(app['Words'] ?? '');
    final byWord = (app['Application'] ?? '').contains('Microsoft');
    if (rendered == 0) return byWord && pages == 1;
    if (words != null && rendered > words / 40 + 1) return false;
    // More than about 1,000 words a page: the saved page count, and the
    // marks saved with it, are out of date.
    if (words != null && pages != null && pages > 0 && words / pages > 1000) {
      return false;
    }
    if (pages != null && pages > 1) {
      final explicit =
          RegExp(r'<w:br\b[^>]*w:type="page"').allMatches(main).length +
          _count(main, '<w:pageBreakBefore');
      if (rendered + explicit < 0.5 * (pages - 1)) return false;
    }
    return true;
  }
}

/// Language: the text detector first; Word's own language tags settle an
/// unknown result when 80% or more of them agree (plan 4.6).
String _language(String sample, String main) {
  final detected = detectLanguage(sample);
  if (detected != 'unknown') return detected;
  final tags = RegExp(r'<w:lang\b[^>]*\bw:val="([a-zA-Z]{2,3})')
      .allMatches(main)
      .map((m) => m.group(1)!.toLowerCase())
      .toList();
  if (tags.length < 5) return detected;
  final byTag = <String, int>{};
  for (final t in tags) {
    byTag[t] = (byTag[t] ?? 0) + 1;
  }
  final top = byTag.entries.reduce((a, b) => a.value >= b.value ? a : b);
  final supported = top.key == 'en' || top.key == 'hi';
  return supported && top.value >= 0.8 * tags.length ? top.key : detected;
}

int _count(String s, String needle) {
  var n = 0;
  var i = s.indexOf(needle);
  while (i >= 0) {
    n++;
    i = s.indexOf(needle, i + needle.length);
  }
  return n;
}

int _max(int a, int b) => a > b ? a : b;

/// The simple text children of a properties part (core.xml, app.xml), by
/// local name.
class _Props {
  static Map<String, String> parse(String? xml) {
    if (xml == null) return const {};
    try {
      final root = XmlDocument.parse(xml).rootElement;
      return {
        for (final e in root.childElements)
          if (e.childElements.isEmpty) e.localName: e.innerText.trim(),
      };
    } on XmlException {
      return const {};
    }
  }
}
