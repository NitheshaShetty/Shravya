import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';
import 'package:test/test.dart';

import 'support/typeset.dart';

String pad(int n) => n.toString().padLeft(2, '0');

void main() {
  group('D1 characters to words', () {
    test('text drawn one character at a time joins into words', () {
      final words = charsToWords(typeset(const L('Hello world', 50, 100)));
      expect(words.map((w) => w.text), ['Hello', 'world']);
    });

    test(
      'a gap wider than 0.3 x font size splits words, even with no space',
      () {
        final chars = [
          ...typeset(const L('Price', 50, 100)),
          ...typeset(const L('Total', 50 + 5 * 5 + 6, 100)), // 6 pt gap, fs 10
        ];
        expect(charsToWords(chars).map((w) => w.text), ['Price', 'Total']);
      },
    );

    test('overlapping characters of one syllable stay one word', () {
      // Devanagari clusters and ligatures: the second character sits on top
      // of the first instead of after it.
      final chars = [
        ...typeset(const L('k', 50, 100)),
        ...typeset(const L('a', 51, 100)),
        ...typeset(const L('la', 55, 100)),
      ];
      expect(charsToWords(chars).map((w) => w.text), ['kala']);
    });

    test('a character wholly to the left starts a new word', () {
      final chars = [
        ...typeset(const L('end', 300, 100)),
        ...typeset(const L('start', 50, 100)),
      ];
      expect(charsToWords(chars).map((w) => w.text), ['end', 'start']);
    });

    test('a superscript stays attached to its word', () {
      final chars = [
        ...typeset(const L('x', 50, 100)),
        ...typeset(const L('2', 55, 96.5, fs: 6)),
      ];
      expect(charsToWords(chars).map((w) => w.text), ['x2']);
    });
  });

  group('D2 words to rows and segments', () {
    test('words are grouped by baseline and ordered left to right', () {
      // Content order deliberately scrambled.
      final chars = [
        ...typeset(const L('second', 50, 130)),
        ...typeset(const L('line', 90, 130)),
        ...typeset(const L('first', 50, 115)),
        ...typeset(const L('line', 85, 115)),
      ];
      final rows = wordsToRows(charsToWords(chars));
      expect(rows.map((r) => r.words.join(' ')), ['first line', 'second line']);
    });

    test('a footnote marker on a raised baseline stays on its row', () {
      final chars = [
        ...typeset(const L('Revenue grew', 50, 100)),
        ...typeset(const L('3', 115, 97, fs: 6)),
      ];
      final rows = wordsToRows(charsToWords(chars));
      expect(rows, hasLength(1));
    });

    test('a wide gap on one row makes two segments', () {
      final chars = typesetAll(const [
        L('left column text', 50, 100),
        L('right column text', 330, 100),
      ]);
      final segs = rowsToSegments(wordsToRows(charsToWords(chars)));
      expect(segs.single.map((s) => s.text), [
        'left column text',
        'right column text',
      ]);
    });
  });

  group('D3 columns and reading order', () {
    List<L> column(double x, double top, int lines, String tag) => [
      for (var i = 0; i < lines; i++)
        L('$tag${i + 1} ${prose(38, i)}', x, top + i * 12),
    ];

    test('two columns are read column by column', () {
      final lines = [...column(50, 100, 20, 'A'), ...column(330, 100, 20, 'B')];
      final chars = typesetAll(lines);
      final segs = mergeTableRows(
        rowsToSegments(wordsToRows(charsToWords(chars))),
      );
      final order = readingOrder(segs, 612, 10).map((o) => o.segment.text);
      final tags = order.map((t) => t.split(' ').first).toList();
      expect(tags, [
        for (var i = 1; i <= 20; i++) 'A$i',
        for (var i = 1; i <= 20; i++) 'B$i',
      ]);
    });

    test('a full-width title is read before the two columns under it', () {
      final lines = [
        const L(
          'A title that spans both of the columns below it on this page',
          50,
          80,
        ),
        ...column(50, 110, 20, 'A'),
        ...column(330, 110, 20, 'B'),
      ];
      final chars = typesetAll(lines);
      final segs = mergeTableRows(
        rowsToSegments(wordsToRows(charsToWords(chars))),
      );
      final gutters = findGutters(segs, 612, 10);
      expect(gutters, hasLength(1));
      final order = readingOrder(segs, 612, 10).map((o) => o.segment.text);
      expect(order.first, startsWith('A title'));
      expect(order.elementAt(1), startsWith('A1 '));
      expect(order.elementAt(21), startsWith('B1 '));
    });

    test('three columns are read left to right', () {
      final lines = [
        for (var i = 0; i < 15; i++) ...[
          L('A${i + 1} ${prose(30, i)}', 40, 100 + i * 12, charWidth: 4),
          L('B${i + 1} ${prose(30, i + 1)}', 220, 100 + i * 12, charWidth: 4),
          L('C${i + 1} ${prose(30, i + 2)}', 400, 100 + i * 12, charWidth: 4),
        ],
      ];
      final chars = typesetAll(lines);
      final segs = mergeTableRows(
        rowsToSegments(wordsToRows(charsToWords(chars))),
      );
      expect(segs.any((s) => s.isTableRow), isFalse);
      final firsts = readingOrder(
        segs,
        612,
        10,
      ).map((o) => o.segment.text.split(' ').first).toList();
      expect(firsts.sublist(0, 2), ['A1', 'A2']);
      expect(firsts[15], 'B1');
      expect(firsts[30], 'C1');
    });

    test('a narrow gutter (1.6 x font size) still separates two columns', () {
      final lines = [
        for (var i = 0; i < 20; i++) ...[
          L('A${i + 1} ${prose(40, i)}', 50, 100 + i * 12),
          // Left column ends at 50 + 44 * 5 = 270; the gutter is 16 pt.
          L('B${i + 1} ${prose(40, i + 3)}', 286, 100 + i * 12),
        ],
      ];
      final chars = typesetAll(lines);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks, hasLength(2));
      expect(blocks.first.text, startsWith('A1 '));
      expect(blocks.last.text, startsWith('B1 '));
    });

    test(
      'three columns with narrow 9 pt gutters are read column by column',
      () {
        final lines = [
          for (var i = 0; i < 20; i++) ...[
            // Fixed-width labels (A01..A20) keep each column's edge straight.
            L('A${pad(i + 1)} ${prose(26, i)}', 40, 100 + i * 12),
            L('B${pad(i + 1)} ${prose(26, i + 1)}', 199, 100 + i * 12),
            L('C${pad(i + 1)} ${prose(26, i + 2)}', 358, 100 + i * 12),
          ],
        ];
        final chars = typesetAll(lines);
        final blocks = layoutPage(page(chars), chars);
        expect(blocks.map((b) => b.text.split(' ').first), [
          'A01',
          'B01',
          'C01',
        ]);
      },
    );

    test('a justified single column has no gutter', () {
      // Wide, irregular word gaps, like justified text: they never line up.
      final lines = [
        for (var i = 0; i < 25; i++)
          L(
            prose(70, i).replaceAll(' ', i.isEven ? '  ' : ' '),
            50,
            100 + i * 12,
          ),
      ];
      final chars = typesetAll(lines);
      final segs = rowsToSegments(wordsToRows(charsToWords(chars)))
          .expand((r) => r)
          .toList();
      expect(findGutters(segs, 612, 10), isEmpty);
      expect(layoutPage(page(chars), chars), hasLength(1));
    });

    test('a single column with a ragged right edge has no gutter', () {
      final lines = [
        for (var i = 0; i < 25; i++)
          L(prose(60 + (i * 7) % 30, i), 50, 100 + i * 12),
      ];
      final chars = typesetAll(lines);
      final segs = rowsToSegments(wordsToRows(charsToWords(chars)))
          .expand((r) => r)
          .toList();
      expect(findGutters(segs, 612, 10), isEmpty);
    });
  });

  group('D4 blocks', () {
    test('extra space between lines starts a new paragraph', () {
      final texts = blockTexts(const [
        L('First paragraph line one', 50, 100),
        L('and line two.', 50, 112),
        L('Second paragraph starts here', 50, 136),
        L('and ends here.', 50, 148),
      ]);
      expect(texts, [
        'First paragraph line one and line two.',
        'Second paragraph starts here and ends here.',
      ]);
    });

    test('a first-line indent starts a new paragraph', () {
      final texts = blockTexts([
        L(prose(70), 50, 100),
        L('end of the first one', 50, 112),
        L('Indented start of the second', 70, 124),
        L(prose(70, 3), 50, 136),
      ]);
      expect(texts, hasLength(2));
      expect(texts[1], startsWith('Indented start'));
    });

    test('a short last line ending a sentence closes the paragraph', () {
      final texts = blockTexts([
        L(prose(80), 50, 100),
        const L('short last line.', 50, 112),
        L('Next paragraph ${prose(60, 2)}', 50, 124),
      ]);
      expect(texts, hasLength(2));
    });

    test('bullet and numbered items become list items; wrapped lines join', () {
      final chars = typesetAll(const [
        L('• First item that wraps', 50, 100),
        L('onto a second line', 60, 112),
        L('• Second item', 50, 124),
        L('1. Numbered item', 50, 136),
        L('2) Another one', 50, 148),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks.map((b) => b.kind), everyElement(BlockKind.listItem));
      expect(blocks.map((b) => b.text), [
        '• First item that wraps onto a second line',
        '• Second item',
        '1. Numbered item',
        '2) Another one',
      ]);
    });

    test('a bold heading is its own block, marked heading-like', () {
      final chars = typesetAll([
        const L('Overview', 50, 100, weight: 700),
        L(prose(70), 50, 114),
        L(prose(70, 4), 50, 126),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks, hasLength(2));
      expect(blocks.first.text, 'Overview');
      expect(blocks.first.headingLike, isTrue);
      expect(blocks.first.fontWeight, 700); // D7 side record
      expect(blocks.last.headingLike, isFalse);
    });

    test('a larger heading is its own block', () {
      final chars = typesetAll([
        const L('Pricing', 50, 100, fs: 16),
        L(prose(70), 50, 116),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks.first.text, 'Pricing');
      expect(blocks.first.headingLike, isTrue);
      expect(blocks.first.fontSize, closeTo(16, 0.01)); // D7 side record
    });

    test('blocks never cross columns', () {
      final lines = [
        for (var i = 0; i < 20; i++) ...[
          L(prose(38, i), 50, 100 + i * 12),
          L(prose(38, i + 5), 330, 100 + i * 12),
        ],
      ];
      expect(blockTexts(lines), hasLength(2));
    });
  });

  group('D5 tables', () {
    test('a 4 x 3 table gives one block per row, cells joined by ", "', () {
      final chars = typesetAll(const [
        L('Phase', 50, 100),
        L('Duration', 220, 100),
        L('Owner', 400, 100),
        L('Discovery', 50, 114),
        L('2 weeks', 220, 114),
        L('Product', 400, 114),
        L('Build', 50, 128),
        L('6 weeks', 220, 128),
        L('Engineering', 400, 128),
        L('Launch', 50, 142),
        L('1 week', 220, 142),
        L('Marketing', 400, 142),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks.map((b) => b.text), [
        'Phase, Duration, Owner',
        'Discovery, 2 weeks, Product',
        'Build, 6 weeks, Engineering',
        'Launch, 1 week, Marketing',
      ]);
      expect(blocks.every((b) => b.isTableRow), isTrue);
    });

    test('a table in the left column does not take in the right column', () {
      final lines = [
        for (var i = 0; i < 4; i++) ...[
          L('Row$i', 50, 100 + i * 14),
          L('${i}1', 120, 100 + i * 14),
          L('${i}2', 170, 100 + i * 14),
          L('${i}3', 220, 100 + i * 14),
          L('Right column text line ${i + 1} goes here', 330, 100 + i * 14),
        ],
        for (var i = 4; i < 20; i++) ...[
          L('Left column prose ${prose(30, i)}', 50, 100 + i * 14),
          L('Right column text line ${i + 1} goes here', 330, 100 + i * 14),
        ],
      ];
      final chars = typesetAll(lines);
      final blocks = layoutPage(page(chars), chars);
      final rows = blocks.where((b) => b.isTableRow).map((b) => b.text);
      expect(rows, hasLength(4));
      expect(rows.every((t) => !t.contains('Right column')), isTrue);
    });

    test('ordinary paragraphs are not tables', () {
      final chars = typesetAll([
        for (var i = 0; i < 6; i++) L(prose(80, i), 50, 100 + i * 12),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks.any((b) => b.isTableRow), isFalse);
    });

    test('two rows of three cells are too few to be a table', () {
      final chars = typesetAll(const [
        L('Name', 50, 100),
        L('Role', 220, 100),
        L('Team', 400, 100),
        L('Asha', 50, 114),
        L('Lead', 220, 114),
        L('Audio', 400, 114),
      ]);
      final blocks = layoutPage(page(chars), chars);
      expect(blocks.any((b) => b.isTableRow), isFalse);
    });
  });

  group('D6 paragraphs across pages', () {
    test('continues when the next page carries on in lower case', () {
      expect(
        continuationMarks([
          ['Intro.', 'The app turns documents into audio so that people'],
          ['can listen while they walk.'],
        ]),
        [1, null],
      );
    });

    test('does not continue after a full stop', () {
      expect(
        continuationMarks([
          ['The paragraph ends here.'],
          ['another paragraph starts in lower case'],
        ]),
        [null, null],
      );
    });

    test('skips a page number between the two halves', () {
      expect(
        continuationMarks([
          ['Pricing has two tiers, and the free one', '12'],
          ['13', 'includes native voices.'],
        ]),
        [0, null],
      );
    });

    test('does not continue into a capitalised sentence', () {
      expect(
        continuationMarks([
          ['A heading without a full stop'],
          ['This starts a new sentence.'],
        ]),
        [null, null],
      );
    });

    test('a page with no text breaks the chain', () {
      expect(
        continuationMarks([
          ['words that stop mid'],
          <String>[],
          ['sentence on a later page'],
        ]),
        [null, null, null],
      );
    });
  });
}
