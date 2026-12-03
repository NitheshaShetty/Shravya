import 'dart:async';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:test/test.dart';

import 'package:shravya_extract_core/testing.dart' show RecordingSink;

import 'support/pdf_fixtures.dart';

const _docId = '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d';
const _validating = ExtractionOptions(validateOutput: true);

/// Top-level, so the worker isolate can create the extractor.
Extractor pdfFactory() => const PdfExtractor();

ExtractionInput _input(String path) => ExtractionInput(
  path: path,
  fileName: path.split(RegExp(r'[\\/]')).last,
  documentId: _docId,
);

Matcher _fails(String code) =>
    throwsA(isA<ExtractionException>().having((e) => e.code, 'code', code));

void main() {
  late Directory tmp;
  late PdfFixtures fx;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('shravya_extractor_');
    fx = PdfFixtures(tmp);
  });
  tearDownAll(() => tmp.delete(recursive: true));

  Future<(PdfExtractionResult, RecordingSink)> run(
    String path, {
    ExtractionOptions options = _validating,
    void Function(ExtractionProgress)? onProgress,
  }) async {
    final sink = RecordingSink();
    final result = await const PdfExtractor().extract(
      _input(path),
      sink,
      options: options,
      onProgress: onProgress,
    );
    return (result, sink);
  }

  List<Block> blocks(RecordingSink sink) => [
    for (final c in sink.chunks) ...c.blocks,
  ];

  group('E4 acceptance (spec section 8)', () {
    test(
      'AC3: 120 pages, every block on its own page, page 42 is page 42',
      () async {
        final (r, sink) = await run(await fx.numberedPages(120));
        expect(r.manifest.pageCount, 120);
        expect(sink.chunks.map((c) => c.chunk), [1, 2, 3, 4, 5, 6]);
        expect(sink.events.last, 'complete');
        for (final b in blocks(sink)) {
          expect(b.text, contains('This is page ${b.page}.'));
          expect(b.id, startsWith('p${b.page}-'));
        }
        final p42 = blocks(sink).where((b) => b.page == 42).toList();
        expect(p42.single.text, 'This is page 42.');
        expect(r.manifest.pageKind, PageKind.pdf);
        expect(r.manifest.hasSections, isFalse);
        expect(r.manifest.language, 'en');
      },
    );

    test('AC4: page labels match the PDF (none, i, ii, 1, 2)', () async {
      final (r, _) = await run(await fx.labelled());
      expect(r.manifest.pages.map((p) => p.label), [null, 'i', 'ii', '1', '2']);
    });

    test('AC5: an image-only page has hasText false and no blocks', () async {
      final (r, sink) = await run(await fx.imageOnlyMiddle());
      final p2 = r.manifest.pages[1];
      expect(p2.hasText, isFalse);
      expect(p2.blockCount, 0);
      expect(blocks(sink).where((b) => b.page == 2), isEmpty);
      expect(r.report.pagesWithoutText, 1);
      expect(p2.content, PageContent.pictureOnly); // ST-07
      expect(r.verdict.kind, VerdictKind.readable);
      expect(r.verdict.pictureOnlyPages, [2]);
    });

    test(
      'AC6: a paragraph across a page break is split, first half continues',
      () async {
        final (_, sink) = await run(await fx.paragraphAcrossPages());
        final all = blocks(sink);
        final p1last = all.lastWhere((b) => b.page == 1);
        expect(
          p1last.text,
          'The app turns documents into audio so that people',
        );
        expect(p1last.continues, isTrue);
        expect(all.where((b) => b.continues), hasLength(1));
        expect(
          all.firstWhere((b) => b.page == 2).text,
          'can listen while they walk.',
        );
      },
    );

    test('a scanned document completes, with the verdict scanned', () async {
      final (r, sink) = await run(await fx.scanned(5));
      expect(r.manifest.pages.every((p) => !p.hasText), isTrue);
      expect(blocks(sink), isEmpty);
      expect(r.verdict.kind, VerdictKind.scanned);
      expect(
        r.manifest.pages.every((p) => p.content == PageContent.pictureOnly),
        isTrue,
      );
      expect(sink.events.last, 'complete');
    });

    test('ST-07 D3: blank, drawing, rules, form image', () async {
      final (r, _) = await run(await fx.pictureKinds());
      expect(
        [for (final p in r.manifest.pages) p.content],
        [
          PageContent.text,
          PageContent.blank,
          PageContent.pictureOnly,
          PageContent.blank,
          PageContent.pictureOnly,
          PageContent.text,
        ],
      );
      expect(r.verdict.kind, VerdictKind.readable);
      expect(r.verdict.pictureOnlyPages, [3, 5]);
      expect(r.verdict.blankPages, [2, 4]);
      expect(r.report.pictures, 2);
    });

    test('ST-07: a blank PDF is empty, every page blank', () async {
      final (r, sink) = await run(await fx.blank(3));
      expect(blocks(sink), isEmpty);
      expect(
        r.manifest.pages.every((p) => p.content == PageContent.blank),
        isTrue,
      );
      expect(r.verdict.kind, VerdictKind.empty);
    });

    test('ST-07 D3: scanned pages with printed page numbers', () async {
      final (r, sink) = await run(await fx.scannedWithNumbers(8));
      expect(
        blocks(sink).every((b) => b.role == BlockRole.pageNumber),
        isTrue,
        reason: blocks(sink).map((b) => '${b.page}:${b.role.name}').join(' '),
      );
      expect(
        r.manifest.pages.every((p) => p.content == PageContent.pictureOnly),
        isTrue,
      );
      expect(r.verdict.kind, VerdictKind.scanned);
    });

    test('title comes from metadata, else the file name', () async {
      final (withMeta, _) = await run(await fx.headingAndBody());
      expect(withMeta.manifest.title, 'Shravya fixture title');
      final (noMeta, _) = await run(await fx.numberedPages(2));
      expect(noMeta.manifest.title, 'numbered-2');
    });

    test('fingerprint, source and totals', () async {
      final path = await fx.numberedPages(3);
      final (r, _) = await run(path);
      expect(r.manifest.fingerprint, await fingerprintFile(path));
      expect(r.manifest.source.sizeBytes, File(path).lengthSync());
      expect(r.manifest.source.format, SourceFormat.pdf);
      expect(r.manifest.totals.pages, 3);
      expect(r.manifest.totals.words, 12); // "This is page n." x 3
      expect(r.manifest.extractor.name, pdfExtractorName);
    });

    test('progress is reported once per page, 1 to N', () async {
      final seen = <int>[];
      await run(await fx.numberedPages(7), onProgress: (p) => seen.add(p.page));
      expect(seen, [1, 2, 3, 4, 5, 6, 7]);
    });

    test('D7: block styles are kept outside the map', () async {
      final (r, sink) = await run(await fx.headingAndBody());
      final heading = blocks(sink).firstWhere((b) => b.text == 'Heading');
      final style = r.blockStyles[heading.id]!;
      expect(style.headingLike, isTrue);
      expect(style.fontSize, closeTo(24, 0.5));
    });

    test('pickTitle rejects placeholder titles', () {
      expect(pickTitle('Untitled', 'report.pdf'), 'report');
      expect(pickTitle('Microsoft Word - draft.docx', 'draft.pdf'), 'draft');
      expect(pickTitle('  ', 'a.b.pdf'), 'a.b');
      expect(pickTitle('Q3 Product Spec', 'x.pdf'), 'Q3 Product Spec');
    });
  });

  group('ST-05: sections', () {
    test(
      'a usable outline gives sections at depth 1 to 3, on their pages',
      () async {
        final (r, sink) = await run(await fx.withOutline());
        expect(r.sectionSource, SectionSource.outline);
        expect(
          [
            for (final s in r.manifest.sections)
              (s.title, s.level, s.startPage, s.parent),
          ],
          [
            ('1 Introduction', 1, 2, null),
            ('1.1 Scope', 2, 2, 's1'),
            ('1.1.1 Detail', 3, 3, 's2'),
            ('2 Methods', 1, 4, null),
          ],
        );
        final b = blocks(sink);
        expect(b.first.section, isNull); // the cover, before any section
        final intro = b.firstWhere((x) => x.text == '1 Introduction');
        expect(intro.kind, BlockKind.heading);
        expect(r.manifest.sections.first.startBlock, intro.id);
        // "Too deep" (depth 4) is no section; its text is inside 1.1.1.
        expect(b.firstWhere((x) => x.text == 'Too deep').section, 's3');
        expect(b.last.section, 's4');
      },
    );

    test('without an outline, headings are detected; the running header '
        'and page numbers are not', () async {
      final (r, sink) = await run(await fx.headingsNoOutline(25));
      expect(r.sectionSource, SectionSource.detected);
      expect(
        [for (final s in r.manifest.sections) (s.title, s.startPage)],
        [
          ('Part 1 Findings', 1),
          ('Part 2 Findings', 6),
          ('Part 3 Findings', 11),
          ('Part 4 Findings', 16),
          ('Part 5 Findings', 21),
        ],
      );
      for (final b in blocks(sink)) {
        final part = ((b.page - 1) ~/ 5) + 1;
        if (b.text == 'A Study of Things') {
          expect(b.kind, isNot(BlockKind.heading));
          // The header comes before the page's heading: on a part's first
          // page it is still in the part before (none before part 1).
          final starts = (b.page - 1) % 5 == 0;
          expect(
            b.section,
            starts ? (part == 1 ? null : 's${part - 1}') : 's$part',
          );
        } else {
          expect(b.section, 's$part');
        }
      }
    });

    test('a one-entry outline is not used; detection runs', () async {
      final (r, _) = await run(await fx.oneEntryOutline());
      expect(r.sectionSource, SectionSource.detected);
      expect(r.manifest.sections.map((s) => s.title), ['Cover', 'Background']);
    });

    test('plain body text: no sections', () async {
      final (r, sink) = await run(await fx.numberedPages(30));
      expect(r.sectionSource, SectionSource.none);
      expect(r.manifest.hasSections, isFalse);
      expect(r.manifest.totals.sections, 0);
      expect(blocks(sink).every((b) => b.section == null), isTrue);
    });
  });

  group('ST-06: cleanup', () {
    test(
      'running header and footer flagged, body untouched, text kept',
      () async {
        final (r, sink) = await run(await fx.runningHeaderFooter(25));
        final b = blocks(sink);
        for (final x in b.where((x) => x.text == 'Shravya Test Report')) {
          expect(x.role, BlockRole.header, reason: 'page ${x.page}');
        }
        for (final x in b.where(
          (x) => x.text.startsWith('Page ') && x.text.contains(' of 25'),
        )) {
          expect(x.role, BlockRole.pageNumber, reason: 'page ${x.page}');
        }
        for (final x in b.where((x) => x.text.contains('ordinary body text'))) {
          expect(x.role, BlockRole.body);
        }
        expect(b.where((x) => x.text == 'Shravya Test Report'), hasLength(25));
        expect(r.manifest.hasSections, isFalse); // headers start no section
      },
    );

    test('a bold repeating footer is a footer, not a section', () async {
      final (r, sink) = await run(await fx.boldFooter(12));
      final b = blocks(sink);
      final foot = b.where((x) => x.text == 'Glenn Research Center').toList();
      expect(foot, hasLength(12));
      for (final x in foot) {
        expect(x.role, BlockRole.footer, reason: 'page ${x.page}');
        expect(x.kind, isNot(BlockKind.heading), reason: 'page ${x.page}');
      }
      final titles = r.manifest.sections.map((s) => s.title).toList();
      expect(titles, isNot(contains('Glenn Research Center')));
      expect(titles, containsAll(['Part 1 Findings', 'Part 2 Findings']));
    });

    test('a word split by a line-end hyphen is joined', () async {
      final (_, sink) = await run(await fx.runningHeaderFooter(5));
      final b = blocks(sink);
      expect(b.any((x) => x.text.contains('long document about')), isTrue);
      expect(b.any((x) => x.text.contains('docu- ment')), isFalse);
    });

    test('a word split over a page break moves back to its page', () async {
      final (_, sink) = await run(await fx.runningHeaderFooter(5));
      final b = blocks(sink);
      final last2 = b
          .where((x) => x.page == 2 && x.role == BlockRole.body)
          .last;
      expect(last2.text, endsWith('the agreement'));
      final first3 = b
          .where((x) => x.page == 3 && x.role == BlockRole.body)
          .first;
      expect(first3.text, startsWith('was signed by everyone.'));
    });
  });

  group('AC10: every error code', () {
    Future<void> expectError(
      String path,
      String code, {
      ExtractionOptions options = _validating,
    }) async {
      final sink = RecordingSink();
      await expectLater(
        const PdfExtractor().extract(_input(path), sink, options: options),
        _fails(code),
      );
      expect(sink.events, ['abort']);
    }

    test('pdf.corrupted for a file that is not a PDF', () async {
      await expectError(await fx.notAPdf(), ExtractionErrors.corrupted);
    });

    test('pdf.corrupted for a truncated PDF', () async {
      await expectError(await fx.truncated(), ExtractionErrors.corrupted);
    });

    test('pdf.tooLarge over the byte limit', () async {
      await expectError(
        await fx.numberedPages(2),
        ExtractionErrors.tooLarge,
        options: const ExtractionOptions(maxBytes: 100),
      );
    });

    test('pdf.tooLarge over the page limit', () async {
      await expectError(
        await fx.numberedPages(3),
        ExtractionErrors.tooLarge,
        options: const ExtractionOptions(maxPages: 2),
      );
    });

    test(
      'pdf.encrypted for a password-protected PDF (made with qpdf)',
      () async {
        final plain = await fx.numberedPages(2);
        final locked = '${tmp.path}/encrypted.pdf';
        final made = await Process.run('qpdf', [
          '--encrypt',
          'user-pass',
          'owner-pass',
          '256',
          '--',
          plain,
          locked,
        ]).then((r) => r.exitCode == 0, onError: (_) => false);
        if (!made) {
          markTestSkipped(
            'qpdf is not installed; the Linux CI job installs it',
          );
          return;
        }
        await expectError(locked, ExtractionErrors.encrypted);
      },
    );

    test(
      'ST-07 D3: an owner-password PDF (no open password) reads (qpdf)',
      () async {
        final plain = await fx.numberedPages(2);
        final locked = '${tmp.path}/owner-only.pdf';
        final made = await Process.run('qpdf', [
          '--encrypt',
          '',
          'owner-pass',
          '256',
          '--extract=n',
          '--modify=none',
          '--',
          plain,
          locked,
        ]).then((r) => r.exitCode == 0, onError: (_) => false);
        if (!made) {
          markTestSkipped(
            'qpdf is not installed; the Linux CI job installs it',
          );
          return;
        }
        final (r, sink) = await run(locked);
        expect(r.manifest.totals.pages, 2);
        expect(blocks(sink).first.text, 'This is page 1.');
        expect(r.verdict.kind, VerdictKind.readable);
      },
    );

    test('pdf.unsupported maps from PDFium security-handler errors', () {
      // No openly licensed XFA-only or unknown-handler PDF exists to commit;
      // the mapping is checked directly (tasks E3).
      expect(openErrorToException(5).code, ExtractionErrors.unsupported);
    });

    test('extract.cancelled when cancelled before the first page', () async {
      final sink = RecordingSink();
      await expectLater(
        const PdfExtractor().extract(
          _input(await fx.numberedPages(3)),
          sink,
          cancel: CancelToken()..cancel(),
        ),
        _fails(ExtractionErrors.cancelled),
      );
      expect(sink.events, ['abort']);
    });
  });

  group('E5 cancel and memory', () {
    test('cancel mid-way through 1,000 pages, in the background isolate, '
        'stops within 1 s with no complete', () async {
      final runner = IsolateExtractor(pdfFactory);
      addTearDown(runner.close);
      final sink = RecordingSink();
      final cancel = CancelToken();
      final started = Completer<void>();
      final job = runner.extract(
        _input(await fx.numberedPages(1000)),
        sink,
        cancel: cancel,
        onProgress: (p) {
          if (p.page >= 5 && !started.isCompleted) started.complete();
        },
      );
      await started.future;
      final sw = Stopwatch()..start();
      cancel.cancel();
      await expectLater(job, _fails(ExtractionErrors.cancelled));
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
      expect(sink.events.last, 'abort');
      expect(sink.events, isNot(contains('complete')));
    });

    test('a 1,000-page PDF: memory growth recorded, output valid', () async {
      final path = await fx.numberedPages(1000);
      final before = ProcessInfo.currentRss;
      var peak = before;
      final sampler = Timer.periodic(const Duration(milliseconds: 50), (_) {
        final rss = ProcessInfo.currentRss;
        if (rss > peak) peak = rss;
      });
      final sw = Stopwatch()..start();
      final (r, sink) = await run(path);
      sw.stop();
      sampler.cancel();
      final growthMb = (peak - before) / (1024 * 1024);
      // The phone budget (150 MB) is checked in group G; this records the
      // desktop figure and catches gross regressions.
      print(
        '1,000 pages: ${sw.elapsedMilliseconds} ms, '
        'peak RSS growth ${growthMb.toStringAsFixed(1)} MB',
      );
      expect(r.manifest.pageCount, 1000);
      expect(sink.chunks, hasLength(50));
      expect(growthMb, lessThan(300));
    });
  });
}
