import 'package:shravya_extract_docx/src/body_reader.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

/// Body items without the final section marker, and the counts.
(List<BodyItem>, BodyCounts) read(String body) {
  final counts = BodyCounts();
  final items = readBody(doc(body), counts).toList();
  expect(items.last, isA<FinalSection>());
  return (items.where((i) => i is! FinalSection).toList(), counts);
}

List<String> texts(String body) => [
  for (final i in read(body).$1)
    if (i is ParaItem) i.text,
];

void main() {
  test('paragraphs in order, with runs, tabs and line breaks', () {
    expect(
      texts(
        p('First.') +
            para(
              run('Two ') +
                  run('runs') +
                  tab +
                  run('tab') +
                  lineBreak +
                  run('br'),
            ) +
            p('Third.'),
      ),
      ['First.', 'Two runs tab br', 'Third.'],
    );
  });

  test('entities and non-breaking hyphens', () {
    expect(texts(para(run('A & B < C') + noBreakHyphen + run('x'))), [
      'A & B < C-x',
    ]);
  });

  test('hidden runs are dropped', () {
    expect(
      texts(para(run('Shown ') + run('secret ', hidden: true) + run('text'))),
      ['Shown text'],
    );
  });

  test('webHidden text is kept (hidden only in web layout view)', () {
    expect(
      texts(
        para(
          '${run('Introduction')}$tab'
          '<w:r><w:rPr><w:webHidden/></w:rPr><w:t>9</w:t></w:r>',
        ),
      ),
      ['Introduction 9'],
    );
  });

  test('tracked changes: insertions kept, deletions dropped', () {
    expect(
      texts(para(run('Keep ') + deleted('gone ') + inserted(run('added')))),
      ['Keep added'],
    );
  });

  test('fields: the displayed result is kept, the code dropped', () {
    expect(
      texts(
        para(
              run('Date: ') +
                  field(r'DATE \@ "d MMMM yyyy"', '1 December 2026'),
            ) +
            para(run('Page ') + simpleField('PAGE', '7')),
      ),
      ['Date: 1 December 2026', 'Page 7'],
    );
  });

  test('hyperlinks and content controls are read in place', () {
    expect(
      texts(
        para(
          run('See ') +
              hyperlink(run('the site')) +
              contentControl(run(' now')),
        ),
      ),
      ['See the site now'],
    );
  });

  test('a text box comes after its paragraph, once (Choice, not Fallback)', () {
    final items = read(
      para(run('Anchor') + textBox([p('Boxed one'), p('Boxed two')])) +
          p('After'),
    ).$1;
    final ps = items.whereType<ParaItem>().toList();
    expect(
      [for (final i in ps) i.text],
      ['Anchor', 'Boxed one', 'Boxed two', 'After'],
    );
    expect(ps.where((i) => i.inTextBox).length, 2);
  });

  test('page breaks and rendered breaks are marked at their offset', () {
    final (items, counts) = read(
      para(run('Before') + pageBreak + run('After')) +
          para(renderedBreak + run('Starts a page')) +
          para(run('Mid ') + renderedBreak + run('para')),
    );
    final ps = items.whereType<ParaItem>().toList();
    expect(ps[0].breaks.single.offset, 6);
    expect(ps[0].breaks.single.rendered, isFalse);
    expect(ps[1].breaks.single.offset, 0);
    expect(ps[1].breaks.single.rendered, isTrue);
    expect(ps[2].breaks.single.offset, 4);
    expect(counts.renderedBreaks, 2);
  });

  test('styles, numbering and section ends are kept with the paragraph', () {
    final items = read(
      p('Title text', style: 'Heading1') +
          p('Item', numId: 1, ilvl: 1) +
          sectionEnd(type: 'oddPage'),
    ).$1;
    final ps = items.whereType<ParaItem>().toList();
    expect(ps[0].styleId, 'Heading1');
    expect(ps[1].pPr!.toXmlString(), contains('numId'));
    expect(ps[2].sectPr, isNotNull);
  });

  test('run font sizes: the largest is kept', () {
    final ps = read(para(run('a', sizeHalfPt: 20) + run('b', sizeHalfPt: 36)))
        .$1;
    expect((ps.first as ParaItem).maxRunPt, 18);
  });

  test('symbols: real characters kept, symbol-font glyphs dropped', () {
    expect(
      texts(
        para(
          '${run('Tick')}'
          '<w:r><w:sym w:font="Wingdings" w:char="F0FC"/></w:r>'
          '<w:r><w:sym w:font="Arial" w:char="00A9"/></w:r>',
        ),
      ),
      ['Tick©'],
    );
  });

  test('footnotes, endnotes, comments, equations and images are counted', () {
    final (items, counts) = read(
      para(run('Text') + footnoteRef + endnoteRef + commentRef) +
          para(equation + run(' after maths')) +
          para(image) +
          para(run('Box') + textBox([p('In box')])),
    );
    expect(counts.footnotes, 1);
    expect(counts.endnotes, 1);
    expect(counts.comments, 1);
    expect(counts.equations, 1);
    expect(counts.images, 2); // the picture and the text box's drawing
    expect(
      [for (final i in items.whereType<ParaItem>()) i.text],
      ['Text', ' after maths', '', 'Box', 'In box'],
    );
  });

  group('tables', () {
    test('rows and cells, with spans, merges and widths', () {
      final items = read(
        table([
          row(['Name', 'Role', 'Team']),
          row([cell('Asha', vMerge: 'restart'), cell('Lead', span: 2)]),
          row([cell('', vMerge: 'continue'), 'Dev', 'Apps']),
        ]),
      ).$1;
      final t = items.single as TableItem;
      expect(t.gridTwips, [2000, 2000, 2000]);
      expect(t.rows.length, 3);
      expect(t.rows[1].cells[1].span, 2);
      expect(t.rows[1].cells[0].vMerge, 'restart');
      expect(t.rows[2].cells[0].vMerge, 'continue');
      expect(t.rows[0].cells[0].widthTwips, 2000);
      expect((t.rows[0].cells[2].content.single as ParaItem).text, 'Team');
    });

    test('a nested table stays inside its cell', () {
      final items = read(
        table([
              row([
                cell(
                  p('Outer') +
                      table([
                        row(['in1', 'in2']),
                      ], columns: 2),
                ),
                'Right',
              ]),
            ]) +
            p('After'),
      ).$1;
      expect(items.length, 2);
      final outer = items.first as TableItem;
      final content = outer.rows.single.cells.first.content;
      expect(content.first, isA<ParaItem>());
      expect(content.last, isA<TableItem>());
      expect((items.last as ParaItem).text, 'After');
    });

    test('a break inside a row is reported by the row', () {
      final t =
          read(
                table([
                  row([cell(para(renderedBreak + run('x'))), 'y']),
                ]),
              ).$1.single
              as TableItem;
      expect(t.rows.single.breakAtStart, isFalse); // rendered, at the start
      expect(t.rows.single.breakInside, isNull);
    });

    test("Word's marks for a row split over a page count once", () {
      // Mid-text in cell 1, at the start of cell 2's second paragraph.
      final t =
          read(
                table([
                  row([
                    cell(para(run('Long text ') + renderedBreak + run('more'))),
                    cell(p('top') + para(renderedBreak + run('next page'))),
                  ]),
                ]),
              ).$1.single
              as TableItem;
      expect(t.rows.single.breakAtStart, isNull);
      expect(t.rows.single.breakInside, isFalse);
    });

    test('a row starting a page, marked in every cell, is one start', () {
      final t =
          read(
                table([
                  row([
                    cell(para(renderedBreak + run('a'))),
                    cell(para(renderedBreak + run('b'))),
                  ]),
                ]),
              ).$1.single
              as TableItem;
      expect(t.rows.single.breakAtStart, isFalse);
      expect(t.rows.single.breakInside, isNull);
    });

    test('a break after text in a cell is inside the row', () {
      final t =
          read(
                table([
                  row([
                    cell(
                      p('Long cell text') + para(renderedBreak + run('more')),
                    ),
                    cell(para(run('ends with') + pageBreak)),
                  ]),
                ]),
              ).$1.single
              as TableItem;
      expect(t.rows.single.breakAtStart, isNull);
      expect(t.rows.single.breakInside, isTrue); // explicit wins
    });
  });
}
