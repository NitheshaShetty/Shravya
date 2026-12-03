import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_docx/src/blocks.dart';
import 'package:shravya_extract_docx/src/body_reader.dart';
import 'package:shravya_extract_docx/src/layout_model.dart';
import 'package:shravya_extract_docx/src/numbering.dart';
import 'package:shravya_extract_docx/src/paginator.dart';
import 'package:shravya_extract_docx/src/section_props.dart';
import 'package:shravya_extract_docx/src/styles.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

/// Pages of [body]: each page's blocks.
List<List<PendingBlock<int>>> paginate(
  String body, {
  bool rendered = false,
  String? finalSectPr,
}) {
  final xml = doc(body, finalSectPr: finalSectPr);
  final builder = BlockBuilder(
    StyleSheet.parse('<w:styles xmlns:w="$wNs">$defaultStyles</w:styles>'),
    Numbering.parse(
      '<w:numbering xmlns:w="$wNs">$defaultNumbering</w:numbering>',
    ),
  );
  final pages = <List<PendingBlock<int>>>[];
  final pg = Paginator(
    useRendered: rendered,
    sections: scanSections(xml),
    onPage: (b, _) => pages.add(b),
  );
  for (final item in readBody(xml, BodyCounts())) {
    builder.events(item).forEach(pg.add);
  }
  pg.finish();
  return pages;
}

List<List<String>> texts(List<List<PendingBlock<int>>> pages) => [
  for (final p in pages) [for (final b in p) b.text],
];

/// A sentence of about 60 characters.
String sentence(int i) =>
    'Sentence number $i is here to fill the page with text. ';

void main() {
  group('section settings (D1)', () {
    test('A4 portrait with 1-inch margins', () {
      final s = scanSections(doc(p('x'))).single;
      expect(s.pageWidthPt, closeTo(595.3, 0.1));
      expect(s.columnWidthPt, closeTo(451.3, 0.1));
      expect(s.flowHeightPt, closeTo(697.9, 0.1));
    });

    test('several sections in order, tracked-change copies skipped', () {
      final xml = doc(
        p('a') +
            sectionEnd(landscape: true) +
            p('b') +
            para(
              '',
              sectPr:
                  '<w:sectPr><w:type w:val="continuous"/>'
                  '<w:sectPrChange w:id="1"><w:sectPr><w:type w:val="oddPage"/></w:sectPr></w:sectPrChange>'
                  '</w:sectPr>',
            ),
      );
      final s = scanSections(xml);
      expect(s.length, 3);
      expect(s[0].pageWidthPt, closeTo(841.9, 0.1)); // landscape
      expect(s[1].type, 'continuous');
      expect(s[2].type, 'nextPage');
    });

    test('two columns: narrower width, twice the flow height', () {
      const s = SectionProps(columns: 2, columnSpacePt: 36);
      expect(s.columnWidthPt, (612 - 144 - 36) / 2);
      expect(s.flowHeightPt, (792 - 144) * 2);
    });
  });

  group('space model (D4)', () {
    // Fixed settings, so these hand-computed values test the arithmetic,
    // not the tuned defaults.
    const model = LayoutModel(
      LayoutTuning(latinCharEm: 0.5, lineHeightFactor: 1.17),
    );
    DocBlock block(double pt, {int line = 240, String text = 'x'}) => DocBlock(
      kind: BlockKind.paragraph,
      pieces: [Piece(text)],
      style: ParaStyle(fontSizePt: pt, lineTwips: line),
      fontSizePt: pt,
    );

    test('A4, 11 pt, single spacing', () {
      const a4 = SectionProps(pageWidthPt: 595.3, pageHeightPt: 841.9);
      final b = block(11);
      expect(model.charsPerLine(b, a4), 82); // 451.3 / 5.5
      expect(model.lineHeight(b), closeTo(12.87, 0.01));
    });

    test('Letter, 12 pt, 1.15 spacing', () {
      final b = block(12, line: 276);
      expect(model.charsPerLine(b, SectionProps.fallback), 78); // 468 / 6
      expect(model.lineHeight(b), closeTo(16.15, 0.01));
    });

    test('paragraph height: lines x line height plus spacing', () {
      final b = DocBlock(
        kind: BlockKind.paragraph,
        pieces: [Piece('a' * 200)],
        style: const ParaStyle(
          fontSizePt: 12,
          spaceBefore: 120,
          spaceAfter: 240,
        ),
        fontSizePt: 12,
      );
      // 200 chars at 78 per line = 3 lines of 14.04 pt, plus 6 + 12 pt.
      expect(
        model.blockHeight(b, SectionProps.fallback),
        closeTo(3 * 14.04 + 18, 0.01),
      );
    });

    test('table row: the tallest cell decides', () {
      final b = DocBlock(
        kind: BlockKind.tableRow,
        pieces: [const Piece('row')],
        style: const ParaStyle(fontSizePt: 10),
        fontSizePt: 10,
        cells: const [
          CellMetrics(10, 2880, 1), // 2 inches: one line
          CellMetrics(300, 2880, 2), // 131.2 pt / 5 = 26 per line: 12 lines + 1
        ],
      );
      expect(
        model.blockHeight(b, SectionProps.fallback),
        closeTo(13 * 11.7 + 2, 0.01),
      );
    });
  });

  group('splitPoint', () {
    test('after the last sentence end that fits', () {
      const t = 'First sentence. Second one here. Third.';
      expect(splitPoint(t, 20), 16);
      expect(splitPoint(t, 34), 33);
      expect(splitPoint(t, 5), isNull);
    });

    test('common abbreviations are not sentence ends', () {
      const t = 'See Dr. Rao and e.g. the notes. Then more text follows.';
      expect(splitPoint(t, 40), 32);
    });

    test('Hindi danda ends a sentence', () {
      expect(splitPoint('यह पहला वाक्य है। यह दूसरा है।', 20), 18);
    });

    test('with word breaks allowed, falls back to the last space', () {
      expect(splitPoint('one two three four', 9), isNull);
      expect(splitPoint('one two three four', 9, allowWordBreak: true), 8);
    });
  });

  group('explicit breaks (D2, AC4)', () {
    test('page breaks, page-break-before and new-page sections', () {
      final pages = paginate(
        p('One') +
            para(run('Two') + pageBreak + run('Three')) +
            p('Four') +
            p('Five', pageBreakBefore: true) +
            sectionEnd() +
            p('Six'),
      );
      expect(texts(pages), [
        ['One', 'Two'],
        ['Three', 'Four'],
        ['Five'],
        ['Six'],
      ]);
    });

    test('a break ending a paragraph, then page-break-before: as in Word, '
        'the paragraph mark makes a page of its own', () {
      final pages = paginate(
        para(run('Two') + pageBreak) + p('Three', pageBreakBefore: true),
      );
      expect(texts(pages), [
        ['Two'],
        <String>[],
        ['Three'],
      ]);
    });

    test('a block after the Nth break is never before page N + 1', () {
      final body = StringBuffer();
      for (var i = 1; i <= 12; i++) {
        body.write(p('Block $i', pageBreakBefore: i > 1));
      }
      final pages = paginate(body.toString());
      for (var i = 0; i < pages.length; i++) {
        expect(pages[i].first.text, 'Block ${i + 1}');
      }
    });

    test('two breaks in a row leave an empty page', () {
      final pages = paginate(para(run('A') + pageBreak + pageBreak + run('B')));
      expect(texts(pages), [
        ['A'],
        <String>[],
        ['B'],
      ]);
    });

    test('text boxes anchored in the last paragraph of a section stay on its '
        'last page', () {
      final pages = paginate(
        p('Cover title') +
            para(textBox([p('Cover box text')]), sectPr: sectPr()) +
            p('Page two'),
      );
      expect(texts(pages), [
        ['Cover title', 'Cover box text'],
        ['Page two'],
      ]);
    });

    test('odd-page sections add no blank filler page', () {
      final pages = paginate(p('A') + sectionEnd(type: 'oddPage') + p('B'));
      expect(pages.length, 2);
    });

    test('a section of type continuous does not start a page', () {
      // A section's own type says how it starts; here the second one.
      final pages = paginate(
        p('A') + sectionEnd() + p('B'),
        finalSectPr: sectPr(type: 'continuous'),
      );
      expect(pages.length, 1);
    });
  });

  group("Word's rendered layout (D3, AC5)", () {
    test('rendered breaks decide the pages; page 12 is page 12', () {
      final body = StringBuffer();
      for (var i = 1; i <= 15; i++) {
        body.write(para((i > 1 ? renderedBreak : '') + run('Word page $i')));
      }
      final pages = paginate(body.toString(), rendered: true);
      expect(pages.length, 15);
      expect(pages[11].single.text, 'Word page 12');
    });

    test('a rendered break after an explicit break is the same page', () {
      final pages = paginate(
        para(run('A') + pageBreak) + para(renderedBreak + run('B')),
        rendered: true,
      );
      expect(texts(pages), [
        ['A'],
        ['B'],
      ]);
    });

    test('a mid-paragraph rendered break splits it, first part continues', () {
      final pages = paginate(
        para(
          run('The start of a long ') +
              renderedBreak +
              run('paragraph ends here.'),
        ),
        rendered: true,
      );
      expect(texts(pages), [
        ['The start of a long'],
        ['paragraph ends here.'],
      ]);
      expect(pages[0].single.continues, isTrue);
      expect(pages[1].single.continues, isFalse);
    });

    test('a row Word split over three pages gives three pages', () {
      final pages = paginate(
        table([
          row(['Head', 'Row']),
          row([
            cell(
              p('One') +
                  para(renderedBreak + run('Two')) +
                  para(renderedBreak + run('Three')),
            ),
            cell(p('a') + para(renderedBreak + run('b'))),
          ]),
          row(['After', 'row']),
        ]),
        rendered: true,
      );
      expect(texts(pages), [
        ['Head, Row', 'One, a'],
        ['Two, b'],
        ['Three', 'After, row'],
      ]);
      expect(pages[0].last.continues, isTrue);
      expect(pages[1].single.continues, isTrue);
      expect(pages[2].first.continues, isFalse);
    });

    test('in estimate mode the same row stays whole', () {
      final pages = paginate(
        table([
          row(['Head', 'Row']),
          row([
            cell(p('One') + para(renderedBreak + run('Two'))),
            cell(p('a')),
          ]),
        ]),
      );
      expect(texts(pages), [
        ['Head, Row', 'One, a Two'],
      ]);
    });

    test('a page holding only a picture keeps its own page', () {
      final pages = paginate(
        p('Text') +
            para(renderedBreak + image) +
            para(renderedBreak + run('After')),
        rendered: true,
      );
      expect(texts(pages), [
        ['Text'],
        <String>[],
        ['After'],
      ]);
    });

    test(
      'a table of contents has no Word marks, so its pages are estimated',
      () {
        const begin =
            '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
            r'<w:r><w:instrText xml:space="preserve"> TOC \o "1-3" </w:instrText></w:r>'
            '<w:r><w:fldChar w:fldCharType="separate"/></w:r>';
        const end = '<w:r><w:fldChar w:fldCharType="end"/></w:r>';
        final toc = [
          para(begin + run('Entry 1')),
          for (var i = 2; i < 120; i++) p('Entry $i'),
          para(run('Entry 120') + end),
        ].join();
        final pages = paginate(
          toc + para(renderedBreak + run('Chapter 1 starts on a new page')),
          rendered: true,
        );
        // 120 contents lines of about 21.9 pt: three pages, then Chapter 1.
        expect(pages.length, greaterThanOrEqualTo(4));
        expect(pages.last.single.text, 'Chapter 1 starts on a new page');
        expect(pages.first.first.text, 'Entry 1');
      },
    );

    test('a page Word left unmarked is recovered when the gap is large', () {
      // About three pages of paragraphs with a mark only at the start of
      // the last one: Word left two page starts out.
      final body = [
        for (var i = 1; i <= 90; i++) p('Line $i of a long stretch of text.'),
        para(renderedBreak + run('Marked page')),
      ].join();
      final pages = paginate(body, rendered: true);
      expect(pages.length, greaterThanOrEqualTo(3));
      expect(pages.last.single.text, 'Marked page');
    });

    test('estimate mode ignores rendered breaks', () {
      final pages = paginate(p('A') + para(renderedBreak + run('B')));
      expect(pages.length, 1);
    });
  });

  group('estimated pages (D5, AC6)', () {
    test('a paragraph longer than a page splits at sentence ends', () {
      // 150 sentences of ~57 chars at 82 chars per 12.9 pt line: about
      // 105 lines, two pages of 54.
      final long = [for (var i = 1; i <= 150; i++) sentence(i)].join();
      final pages = paginate(p(long));
      expect(pages.length, greaterThanOrEqualTo(2));
      for (final page in pages.take(pages.length - 1)) {
        expect(page.last.continues, isTrue);
        expect(page.last.text, endsWith('.'));
      }
      expect(pages.last.last.continues, isFalse);
      // Nothing lost or repeated.
      final joined = [
        for (final pg in pages)
          for (final b in pg) b.text,
      ].join(' ');
      expect(joined, long.trim());
    });

    test('paragraphs fill pages in order, with no split mid-sentence', () {
      final body = [for (var i = 1; i <= 200; i++) p(sentence(i))].join();
      final pages = paginate(body);
      expect(pages.length, greaterThan(2));
      final all = [
        for (final pg in pages)
          for (final b in pg) b.text,
      ];
      expect(all.length, 200);
    });

    test('a table longer than a page flows by whole rows', () {
      final rows = [
        for (var i = 1; i <= 120; i++) row(['Row $i', 'Value $i', 'Note $i']),
      ];
      final pages = paginate(table(rows));
      expect(pages.length, greaterThan(1));
      final all = [
        for (final pg in pages)
          for (final b in pg) b.text,
      ];
      expect(all.length, 120);
      expect(all.first, 'Row 1, Value 1, Note 1');
    });

    test('a heading at the bottom of a page moves to the next page', () {
      // Fill a page nearly to the end, then a heading and a long paragraph.
      // 30 short paragraphs of 21.9 pt fill 657 of 698 pt; the 32 pt heading
      // still fits, the paragraph after it doesn't.
      final filler = [for (var i = 1; i <= 30; i++) p('Line $i.')].join();
      final pages = paginate(
        filler +
            p('Next chapter', style: 'Heading1') +
            p([for (var i = 1; i <= 30; i++) sentence(i)].join()),
      );
      final firstOnPage2 = pages[1].first;
      expect(firstOnPage2.text, 'Next chapter');
      expect(firstOnPage2.kind, BlockKind.heading);
      expect(firstOnPage2.extra, 1);
    });

    test('each section is estimated with its own page size', () {
      DocBlock line(String t) => DocBlock(
        kind: BlockKind.paragraph,
        pieces: [Piece(t)],
        style: const ParaStyle(fontSizePt: 10),
        fontSizePt: 10,
      );
      var pages = 0;
      final pg = Paginator(
        useRendered: false,
        // A tiny page (the 72 pt minimum: 6 lines of 11.7 pt), then Letter.
        sections: const [
          SectionProps(
            type: 'nextPage',
            pageHeightPt: 180,
            marginTopPt: 72,
            marginBottomPt: 72,
          ),
          SectionProps(),
        ],
        onPage: (_, _) => pages++,
      );
      for (var i = 0; i < 9; i++) {
        pg.add(line('Tiny page line $i'));
      }
      expect(pages, 1); // 9 lines on 6-line pages: 1 full page closed
      pg.add(
        SectionEnd(parsePPr('<w:sectPr xmlns:w="$wNs"/>'), isFinal: false),
      );
      expect(pages, 2); // the section end closes the second tiny page
      for (var i = 0; i < 30; i++) {
        pg.add(line('Letter page line $i'));
      }
      pg.finish();
      expect(pages, 3); // 30 lines fit one Letter page (55 lines)
    });
  });
}
