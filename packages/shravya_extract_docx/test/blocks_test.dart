import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_docx/src/blocks.dart';
import 'package:shravya_extract_docx/src/body_reader.dart';
import 'package:shravya_extract_docx/src/numbering.dart';
import 'package:shravya_extract_docx/src/styles.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

List<DocEvent> events(String body) {
  final builder = BlockBuilder(
    StyleSheet.parse('<w:styles xmlns:w="$wNs">$defaultStyles</w:styles>'),
    Numbering.parse(
      '<w:numbering xmlns:w="$wNs">$defaultNumbering</w:numbering>',
    ),
  );
  return [
    for (final item in readBody(doc(body), BodyCounts()))
      ...builder.events(item),
  ];
}

List<DocBlock> blocks(String body) =>
    events(body).whereType<DocBlock>().toList();

void main() {
  test('kinds: heading with level, list item, paragraph', () {
    final b = blocks(
      p('Report', style: 'Title') +
          p('Intro', style: 'Heading1') +
          p('Detail', style: 'Heading3') +
          p('Body text.') +
          p('First step', numId: 1) +
          p('Bullet point', numId: 2),
    );
    expect(
      [for (final x in b) x.kind],
      [
        BlockKind.heading,
        BlockKind.heading,
        BlockKind.heading,
        BlockKind.paragraph,
        BlockKind.listItem,
        BlockKind.listItem,
      ],
    );
    expect([for (final x in b) x.headingLevel], [0, 1, 3, null, null, null]);
  });

  test('numbered items get their number; bullets do not (Q3)', () {
    final b = blocks(
      p('Install the app', numId: 1) +
          p('Open it', numId: 1) +
          p('Choose a file', numId: 1, ilvl: 1) +
          p('Plain bullet', numId: 2) +
          p('Option', numId: 3),
    );
    expect(
      [for (final x in b) x.text],
      [
        '1. Install the app',
        '2. Open it',
        '2.1. Choose a file',
        'Plain bullet',
        'a) Option',
      ],
    );
  });

  test('text is normalised: whitespace collapsed and trimmed', () {
    expect(
      blocks(para(run('  Two   spaces ') + tab + run(' end '))).single.text,
      'Two spaces end',
    );
  });

  test('an empty paragraph gives an empty block', () {
    expect(blocks(p('')).single.isEmpty, isTrue);
  });

  group('breaks become pieces', () {
    test('a break in the middle splits the text', () {
      final b = blocks(para(run('Before.') + pageBreak + run('After.'))).single;
      expect([for (final x in b.pieces) x.text], ['Before.', 'After.']);
      expect(
        [for (final x in b.pieces) x.breakBefore],
        [null, BreakKind.explicit],
      );
    });

    test('a rendered break at the start marks the whole paragraph', () {
      final b = blocks(para(renderedBreak + run('New page text'))).single;
      expect(b.pieces.single.breakBefore, BreakKind.rendered);
    });

    test('page-break-before comes from the paragraph', () {
      final b = blocks(p('Chapter', pageBreakBefore: true)).single;
      expect(b.pieces.single.breakBefore, BreakKind.explicit);
    });

    test('a break at the end of a paragraph applies to what follows', () {
      final b = blocks(para(run('Last line') + pageBreak)).single;
      expect(b.pieces.length, 2);
      expect(b.pieces.last.text, '');
      expect(b.pieces.last.breakBefore, BreakKind.explicit);
    });

    test('two page breaks in a row leave an empty page', () {
      final b = blocks(para(run('A') + pageBreak + pageBreak + run('B')))
          .single;
      expect([for (final x in b.pieces) x.text], ['A', '', 'B']);
    });

    test('an explicit and a rendered break together count once', () {
      final b = blocks(para(run('A') + pageBreak + renderedBreak + run('B')))
          .single;
      expect([for (final x in b.pieces) x.text], ['A', 'B']);
      expect(b.pieces.last.breakBefore, BreakKind.explicit);
    });
  });

  test('section ends follow their paragraph; the final one comes last', () {
    final e = events(p('One') + sectionEnd(type: 'oddPage') + p('Two'));
    expect(e[0], isA<DocBlock>());
    expect(e[1], isA<DocBlock>()); // the empty paragraph holding the sectPr
    expect(e[2], isA<SectionEnd>());
    expect((e[2] as SectionEnd).isFinal, isFalse);
    expect((e.last as SectionEnd).isFinal, isTrue);
  });

  group('tables (spec 4.4)', () {
    test('one block per row, cells joined by ", ", empty cells skipped', () {
      final b = blocks(
        table([
          row(['Phase', 'Duration', 'Owner']),
          row(['Build', '', 'Engineering']),
        ]),
      );
      expect(
        [for (final x in b) x.kind],
        [BlockKind.tableRow, BlockKind.tableRow],
      );
      expect(
        [for (final x in b) x.text],
        ['Phase, Duration, Owner', 'Build, Engineering'],
      );
      expect(b.first.cells!.length, 3);
    });

    test('merged cells are read once', () {
      final b = blocks(
        table([
          row([cell('Team A', vMerge: 'restart'), 'Asha', 'Lead']),
          row([cell('', vMerge: 'continue'), 'Ravi', 'Dev']),
          row([cell('Summary', span: 3)]),
        ]),
      );
      expect(
        [for (final x in b) x.text],
        ['Team A, Asha, Lead', 'Ravi, Dev', 'Summary'],
      );
    });

    test('a nested table is flattened into its cell', () {
      final b = blocks(
        table([
          row(['Item', 'Parts']),
          row([
            'Kit',
            cell(
              table([
                row(['bolt', '4']),
                row(['nut', '8']),
              ], columns: 2),
            ),
          ]),
        ]),
      );
      expect(b.last.text, 'Kit, bolt, 4 nut, 8');
    });

    test('a one-column layout table is read as paragraphs', () {
      final b = blocks(
        table([
          row([cell(p('Note', style: 'Heading2'))]),
          row([cell(p('Some boxed text.'))]),
        ], columns: 1),
      );
      expect(
        [for (final x in b) x.kind],
        [BlockKind.heading, BlockKind.paragraph],
      );
    });

    test('a one-row table is read as paragraphs', () {
      final b = blocks(
        table([
          row(['Left column text', 'Right column text']),
        ]),
      );
      expect(
        [for (final x in b) x.text],
        ['Left column text', 'Right column text'],
      );
    });

    test('a row with a rendered break starts a new page', () {
      final b = blocks(
        table([
          row(['a', 'b']),
          row([cell(para(renderedBreak + run('c'))), 'd']),
        ]),
      );
      expect(b.last.pieces.single.breakBefore, BreakKind.rendered);
    });

    test("a row Word split over pages has one piece per page", () {
      final b = blocks(
        table([
          row([
            cell(p('Start') + para(renderedBreak + run('rest'))),
            cell(p('x') + para(renderedBreak + run('y'))),
          ]),
          row(['next', 'row']),
        ]),
      );
      expect([for (final x in b.first.pieces) x.text], ['Start, x', 'rest, y']);
      expect(
        [for (final x in b.first.pieces) x.breakBefore],
        [null, BreakKind.rendered],
      );
    });

    test('a cell ending with a page break gives a break after the row', () {
      final b = blocks(
        table([
          row([cell(para(run('Last') + pageBreak)), 'x']),
          row(['next', 'row']),
        ]),
      );
      expect([for (final x in b.first.pieces) x.text], ['Last, x', '']);
      expect(b.first.pieces.last.breakBefore, BreakKind.explicit);
    });
  });
}
