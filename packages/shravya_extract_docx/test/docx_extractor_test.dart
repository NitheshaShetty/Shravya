import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:shravya_extract_docx/shravya_extract_docx.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

const _validating = ExtractionOptions(validateOutput: true);

/// Writes [bytes] to a temp file, deleted after the test.
String temp(List<int> bytes, {String name = 'doc.docx'}) {
  final dir = Directory.systemTemp.createTempSync('shravya_docx_');
  addTearDown(() => dir.deleteSync(recursive: true));
  return (File('${dir.path}/$name')..writeAsBytesSync(bytes)).path;
}

ExtractionInput input(String path, {String name = 'doc.docx'}) =>
    ExtractionInput(
      path: path,
      fileName: name,
      documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
    );

Future<(DocxExtractionResult, RecordingSink)> extractDocx(
  List<int> bytes, {
  PaginationMode mode = PaginationMode.auto,
  ExtractionOptions options = _validating,
  String name = 'doc.docx',
}) async {
  final sink = RecordingSink();
  final r =
      await DocxExtractor(
        paginationMode: mode,
        clock: () => DateTime.utc(2026, 12, 1),
      ).extract(
        input(temp(bytes, name: name), name: name),
        sink,
        options: options,
      );
  return (r, sink);
}

List<Block> blocks(RecordingSink s) => [for (final c in s.chunks) ...c.blocks];

/// A DOCX of [pages] Word pages, each starting with a rendered break and
/// saying which page it is.
List<int> wordLaidOut(int pages) => buildDocx(
  [
    for (var i = 1; i <= pages; i++)
      para((i > 1 ? renderedBreak : '') + run('This is Word page $i.')),
  ].join(),
);

/// About 60,000 words over 120 Word pages (500 words each).
List<int> longDocument() {
  final words = List.filled(50, 'word').join(' ');
  final b = StringBuffer();
  for (var page = 1; page <= 120; page++) {
    for (var para0 = 0; para0 < 10; para0++) {
      final first = page > 1 && para0 == 0 ? renderedBreak : '';
      b.write(para(first + run('Page $page part $para0. $words.')));
    }
  }
  return buildDocx(b.toString(), appWords: 61200);
}

void main() {
  group('acceptance (spec section 8)', () {
    test(
      'AC1, AC2: implements the interface; valid map, approximate pages',
      () async {
        final (r, sink) = await extractDocx(buildDocx(p('Hello world.')));
        expect(r.manifest.pageKind, PageKind.approximate);
        expect(r.manifest.source.format, SourceFormat.docx);
        expect(r.manifest.extractor.name, 'shravya-docx');
        expect(r.manifest.pages.every((pg) => pg.label == null), isTrue);
        expect(sink.events.last, 'complete');
        expect(validateDocument(sink.manifest!, sink.chunks), isEmpty);
      },
    );

    test('AC3: document order, headings with levels kept aside', () async {
      final (r, sink) = await extractDocx(
        buildDocx(
          p('Proposal', style: 'Title') +
              p('Scope', style: 'Heading1') +
              p('We will build the reader.') +
              p('Import files', numId: 1) +
              p('Listen', numId: 1) +
              table([
                row(['Phase', 'Weeks']),
                row(['Build', '6']),
              ], columns: 2) +
              p('Details', style: 'Heading2'),
        ),
      );
      final b = blocks(sink);
      expect(
        [for (final x in b) x.text],
        [
          'Proposal',
          'Scope',
          'We will build the reader.',
          '1. Import files',
          '2. Listen',
          'Phase, Weeks',
          'Build, 6',
          'Details',
        ],
      );
      expect(
        [for (final x in b) x.kind],
        [
          BlockKind.heading,
          BlockKind.heading,
          BlockKind.paragraph,
          BlockKind.listItem,
          BlockKind.listItem,
          BlockKind.tableRow,
          BlockKind.tableRow,
          BlockKind.heading,
        ],
      );
      expect(r.headingLevels, {b[0].id: 0, b[1].id: 1, b[7].id: 2});
      // Since ST-05, Heading 1 and 2 are sections; Title is not.
      expect(r.manifest.hasSections, isTrue);
      expect(
        [for (final s in r.manifest.sections) s.title],
        ['Scope', 'Details'],
      );
    });

    group('ST-05: sections from Heading 1 to 3', () {
      test('Title is not a section; Heading 1 to 3 are; Heading 4 is inside '
          'its level-3 parent', () async {
        final (r, sink) = await extractDocx(
          buildDocx(
            p('A report', style: 'Title') +
                p('Intro text.') +
                p('One', style: 'Heading1') +
                p('Body one.') +
                p('One point one', style: 'Heading2') +
                p('One point one point one', style: 'Heading3') +
                p('Too deep', style: 'Heading4') +
                p('Body deep.') +
                p('Two', style: 'Heading1') +
                p('Body two.'),
          ),
        );
        final s = r.manifest.sections;
        expect(
          [for (final x in s) (x.title, x.level, x.parent)],
          [
            ('One', 1, null),
            ('One point one', 2, 's1'),
            ('One point one point one', 3, 's2'),
            ('Two', 1, null),
          ],
        );
        expect(r.manifest.totals.sections, 4);
        expect(r.sectionSource, SectionSource.styles);
        final section = {for (final b in blocks(sink)) b.text: b.section};
        expect(section['A report'], isNull);
        expect(section['Intro text.'], isNull);
        expect(section['Body one.'], 's1');
        expect(section['Too deep'], 's3');
        expect(section['Body deep.'], 's3');
        expect(section['Body two.'], 's4');
        final start = blocks(sink).firstWhere((b) => b.text == 'Two');
        expect(s.last.startBlock, start.id);
        expect(start.kind, BlockKind.heading);
      });

      test('ST-06: a References section marks its text as reference', () async {
        final (_, sink) = await extractDocx(
          buildDocx(
            p('Results', style: 'Heading1') +
                p('Our results.') +
                p('References', style: 'Heading1') +
                p('Smith, J. 2020. A paper.') +
                p('Appendix', style: 'Heading1') +
                p('More text.'),
          ),
        );
        final role = {for (final b in blocks(sink)) b.text: b.role};
        expect(role['Our results.'], BlockRole.body);
        expect(role['References'], BlockRole.body);
        expect(role['Smith, J. 2020. A paper.'], BlockRole.reference);
        expect(role['More text.'], BlockRole.body);
      });

      test('Heading 1 then Heading 3 gives level 2', () async {
        final (r, _) = await extractDocx(
          buildDocx(
            p('Top', style: 'Heading1') + p('Skipped', style: 'Heading3'),
          ),
        );
        expect([for (final s in r.manifest.sections) s.level], [1, 2]);
      });

      test('no heading styles: no sections', () async {
        final (r, sink) = await extractDocx(
          buildDocx(p('Only a title', style: 'Title') + p('Plain text.')),
        );
        expect(r.manifest.hasSections, isFalse);
        expect(r.manifest.sections, isEmpty);
        expect(r.manifest.totals.sections, 0);
        expect(r.sectionSource, SectionSource.none);
        expect(blocks(sink).every((b) => b.section == null), isTrue);
      });

      test('sections over many pages and chunks', () async {
        final body = [
          for (var i = 1; i <= 45; i++)
            p('Chapter $i', style: 'Heading1', pageBreakBefore: i > 1) +
                p('Text of chapter $i.'),
        ].join();
        final (r, sink) = await extractDocx(buildDocx(body));
        expect(r.manifest.totals.sections, 45);
        for (final b in blocks(sink)) {
          expect(b.section, 's${b.page}');
        }
      });
    });

    test('AC4: every explicit break starts a new page', () async {
      final body = [
        for (var i = 1; i <= 8; i++) p('Chapter $i', pageBreakBefore: i > 1),
      ].join();
      final (r, sink) = await extractDocx(buildDocx(body));
      expect(r.manifest.totals.pages, 8);
      for (final b in blocks(sink)) {
        expect(b.text, 'Chapter ${b.page}');
      }
    });

    test("AC5: with Word's layout, Word's page 12 is page 12", () async {
      final (r, sink) = await extractDocx(wordLaidOut(15));
      expect(r.usedWordLayout, isTrue);
      expect(r.manifest.totals.pages, 15);
      final p12 = blocks(sink).where((b) => b.page == 12).single;
      expect(p12.text, 'This is Word page 12.');
    });

    group("Word's marks against Word's saved page count (H3)", () {
      List<int> marked(int pages, {required int saved}) => buildDocx(
        [
          for (var i = 1; i <= pages; i++)
            para((i > 1 ? renderedBreak : '') + run('This is Word page $i.')),
        ].join(),
        appPages: saved,
      );

      test('marks giving 15 pages against 10 saved: estimated', () async {
        final (r, _) = await extractDocx(marked(15, saved: 10));
        expect(r.usedWordLayout, isFalse);
        expect(r.manifest.totals.pages, 1); // 15 short lines fit one page
      });

      test('marks giving 11 pages against 10 saved: followed', () async {
        final (r, _) = await extractDocx(marked(11, saved: 10));
        expect(r.usedWordLayout, isTrue);
        expect(r.manifest.totals.pages, 11);
      });

      test(
        'over $wordLayoutCheckMaxPages saved pages the check is skipped',
        () async {
          final (r, _) = await extractDocx(
            marked(200, saved: wordLayoutCheckMaxPages + 1),
          );
          expect(r.usedWordLayout, isTrue);
          expect(r.manifest.totals.pages, 200);
        },
      );
    });

    test("an out-of-date Word layout record is not trusted", () async {
      // Word says 11 pages, but only 1 rendered break was recorded.
      final body = [
        for (var i = 1; i <= 40; i++)
          para((i == 20 ? renderedBreak : '') + run('Paragraph $i. ' * 20)),
      ].join();
      final (r, _) = await extractDocx(
        buildDocx(body, appPages: 11, appWords: 3200),
      );
      expect(r.usedWordLayout, isFalse);
      expect(r.manifest.totals.pages, greaterThan(2));
    });

    test(
      'a saved page count with over 1,000 words a page is not trusted',
      () async {
        final (r, _) = await extractDocx(
          buildDocx(
            p('One') + para(renderedBreak + run('Two')),
            appPages: 2,
            appWords: 5000,
          ),
        );
        expect(r.usedWordLayout, isFalse);
      },
    );

    test('AC5: estimateOnly ignores the layout', () async {
      final (r, _) = await extractDocx(
        wordLaidOut(15),
        mode: PaginationMode.estimateOnly,
      );
      expect(r.usedWordLayout, isFalse);
      expect(r.manifest.totals.pages, 1); // 15 short lines fit one page
    });

    test('AC6: a paragraph across pages splits at a sentence end', () async {
      final long = [
        for (var i = 1; i <= 150; i++)
          'Sentence number $i is here to fill the page with text. ',
      ].join();
      final (r, sink) = await extractDocx(buildDocx(p(long)));
      expect(r.manifest.totals.pages, greaterThan(1));
      final b = blocks(sink);
      for (final x in b.take(b.length - 1)) {
        expect(x.continues, isTrue);
        expect(x.text, endsWith('.'));
      }
      expect(b.last.continues, isFalse);
    });

    test('AC7: tables row by row, merged cells once', () async {
      final (_, sink) = await extractDocx(
        buildDocx(
          table([
            row(['Team', 'Name', 'Role']),
            row([cell('Apps', vMerge: 'restart'), 'Asha', 'Lead']),
            row([cell('', vMerge: 'continue'), 'Ravi', 'Dev']),
          ]),
        ),
      );
      expect(
        [for (final b in blocks(sink)) b.text],
        ['Team, Name, Role', 'Apps, Asha, Lead', 'Ravi, Dev'],
      );
    });
  });

  group('AC11: every error code', () {
    Future<void> expectCode(
      List<int> bytes,
      String code, {
      int? maxBytes,
    }) async {
      final sink = RecordingSink();
      await expectLater(
        const DocxExtractor().extract(
          input(temp(bytes)),
          sink,
          options: ExtractionOptions(maxBytes: maxBytes ?? 50 << 20),
        ),
        throwsA(isA<ExtractionException>().having((e) => e.code, 'code', code)),
      );
      expect(sink.events, ['abort']);
    }

    test(
      'docx.corrupted',
      () => expectCode([1, 2, 3, 4], ExtractionErrors.docxCorrupted),
    );

    test('docx.encrypted', () {
      final ole = [
        0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, //
        ...List.filled(504, 0),
        for (final c in 'EncryptedPackage'.codeUnits) ...[c, 0],
      ];
      return expectCode(ole, ExtractionErrors.docxEncrypted);
    });

    // A real password-protected file, saved by LibreOffice in CI
    // (docx-fixtures workflow, task B4). The password is "shravya".
    test(
      'docx.encrypted (real file saved with a password by LibreOffice)',
      () => expectCode(
        File('test/fixtures/password-protected.docx').readAsBytesSync(),
        ExtractionErrors.docxEncrypted,
      ),
    );

    test('docx.unsupported (Strict Open XML)', () {
      return expectCode(
        buildDocx(p('x'), strict: true),
        ExtractionErrors.docxUnsupported,
      );
    });

    test('docx.tooLarge', () {
      return expectCode(
        buildDocx(p('x')),
        ExtractionErrors.docxTooLarge,
        maxBytes: 100,
      );
    });

    test('extract.cancelled before the first page', () async {
      final sink = RecordingSink();
      final cancel = CancelToken()..cancel();
      await expectLater(
        const DocxExtractor().extract(
          input(temp(buildDocx(p('x')))),
          sink,
          cancel: cancel,
        ),
        throwsA(
          isA<ExtractionException>().having(
            (e) => e.code,
            'code',
            ExtractionErrors.cancelled,
          ),
        ),
      );
      expect(sink.events, ['abort']);
    });
  });

  group('edge cases (spec 5)', () {
    test('an empty document is one page without text', () async {
      final (r, _) = await extractDocx(buildDocx(''));
      expect(r.manifest.totals.pages, 1);
      expect(r.manifest.pages.single.hasText, isFalse);
      expect(r.verdict.kind, VerdictKind.empty);
    });

    test('images only: scanned', () async {
      final (r, _) = await extractDocx(buildDocx(para(image) + para(image)));
      expect(r.verdict.kind, VerdictKind.scanned);
      expect(r.counts.images, 2);
      expect(r.manifest.pages.single.content, PageContent.pictureOnly);
    });

    test('a picture-only page among text pages (ST-07 D1)', () async {
      final (r, _) = await extractDocx(
        buildDocx(
          p(
                'Some words on the first page, enough of them to be a real page of text.',
              ) +
              para(pageBreak + image) +
              para(
                pageBreak +
                    run(
                      'More words on the third page, and a few more to pass twenty.',
                    ),
              ),
        ),
      );
      expect(
        [for (final pg in r.manifest.pages) pg.content],
        [PageContent.text, PageContent.pictureOnly, PageContent.text],
      );
      expect(r.verdict.kind, VerdictKind.readable);
      expect(r.verdict.pictureOnlyPages, [2]);
    });

    test('an empty document: its page is blank (ST-07 D1)', () async {
      final (r, _) = await extractDocx(buildDocx(''));
      expect(r.manifest.pages.single.content, PageContent.blank);
    });

    test('tracked changes and hidden text', () async {
      final (_, sink) = await extractDocx(
        buildDocx(
          para(
            run('Final ') +
                deleted('old ') +
                inserted(run('text')) +
                run(' hidden', hidden: true),
          ),
        ),
      );
      expect(blocks(sink).single.text, 'Final text');
    });

    test('English with some Hindi: both kept, language en', () async {
      final (r, sink) = await extractDocx(
        buildDocx(
          p(
                'This report covers the first release of the reader app for '
                'listening to documents.',
              ) +
              p('यह एक छोटा वाक्य है।'),
        ),
      );
      expect(r.manifest.language, 'en');
      expect(blocks(sink).last.text, 'यह एक छोटा वाक्य है।');
    });

    test(
      'title: metadata, else the first Title paragraph, else file name',
      () async {
        var (r, _) = await extractDocx(
          buildDocx(p('Body'), title: 'Annual Plan'),
        );
        expect(r.manifest.title, 'Annual Plan');
        (r, _) = await extractDocx(
          buildDocx(
            p('My Title', style: 'Title') + p('Body'),
            title: 'Untitled',
          ),
        );
        expect(r.manifest.title, 'My Title');
        (r, _) = await extractDocx(
          buildDocx(p('Body')),
          name: 'notes-2026.docx',
        );
        expect(r.manifest.title, 'notes-2026');
      },
    );

    test('footnotes and comments are counted, not read (Q2)', () async {
      final (r, sink) = await extractDocx(
        buildDocx(para(run('Text') + footnoteRef + commentRef)),
      );
      expect(blocks(sink).single.text, 'Text');
      expect(r.counts.footnotes, 1);
      expect(r.counts.comments, 1);
    });
  });

  group('streaming, progress and the isolate (E2, E4)', () {
    late List<int> long;
    setUpAll(() => long = longDocument());

    test('120 pages: chunks of 20 in order, progress to the end', () async {
      final progress = <ExtractionProgress>[];
      final sink = RecordingSink();
      final r = await const DocxExtractor().extract(
        input(temp(long)),
        sink,
        options: _validating,
        onProgress: progress.add,
      );
      expect(r.usedWordLayout, isTrue);
      expect(r.manifest.totals.pages, 120);
      expect(sink.events, [
        for (var i = 1; i <= 6; i++) 'chunk $i',
        'complete',
      ]);
      expect(progress.last.page, 120);
      expect(progress.last.pageCount, 120);
      final p42 = blocks(sink).where((b) => b.page == 42).first;
      expect(p42.text, startsWith('Page 42 part 0.'));
    });

    test('runs in the background isolate, and cancels within 1 s', () async {
      final runner = IsolateExtractor(docxFactory);
      addTearDown(runner.close);
      final path = temp(long);

      final sink = RecordingSink();
      final r = await runner.extract(input(path), sink);
      expect(r.manifest.totals.pages, 120);

      final cancel = CancelToken();
      final sink2 = RecordingSink();
      final job = runner.extract(
        input(path),
        sink2,
        cancel: cancel,
        onProgress: (p) {
          if (p.page >= 10) cancel.cancel();
        },
      );
      final sw = Stopwatch()..start();
      await expectLater(
        job,
        throwsA(
          isA<ExtractionException>().having(
            (e) => e.code,
            'code',
            ExtractionErrors.cancelled,
          ),
        ),
      );
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
      expect(sink2.events.last, 'abort');
      expect(sink2.events, isNot(contains('complete')));
    });
  });
}

/// Top level, so it can be sent to the worker isolate.
Extractor docxFactory() => const DocxExtractor();
