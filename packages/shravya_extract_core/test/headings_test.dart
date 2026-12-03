import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

/// A block in the middle of a 800-point page unless [top] says otherwise.
StyledBlock blk(
  String text, {
  double size = 10,
  int weight = 400,
  int lines = 1,
  double top = 300,
  BlockKind kind = BlockKind.paragraph,
}) => StyledBlock(
  text: text,
  kind: kind,
  fontSize: size,
  fontWeight: weight,
  lines: lines,
  top: top,
  bottom: top + size * lines,
  pageHeight: 800,
);

final body = blk(
  'This is ordinary body text that runs on for a good number of words. ' * 3,
  lines: 4,
);

/// Pages with a body paragraph, a running header and a page number.
List<StyledBlock> page(int n, List<StyledBlock> extra) => [
  blk('A Study of Things', size: 9, top: 20),
  ...extra,
  body,
  blk('$n', size: 9, top: 770),
];

List<String?> titles(List<SectionStart?> marks) => [
  for (final m in marks) m?.title,
];

void main() {
  group('D3: heading detection', () {
    late HeadingDetector d;
    setUp(() {
      d = HeadingDetector()
        ..learn([
          for (var i = 1; i <= 5; i++) page(i, [blk('Heading $i', size: 16)]),
        ]);
    });

    test('larger short lines are headings; header and page number are not', () {
      final marks = d.marksFor(page(6, [blk('Results', size: 16)]));
      expect(titles(marks), [null, 'Results', null, null]);
    });

    test('bold lines are headings when body text is not bold', () {
      final marks = d.marksFor([blk('Method', weight: 700), body]);
      expect(titles(marks), ['Method', null]);
    });

    test('numbering gives the level; size ranks otherwise', () {
      final d2 = HeadingDetector()
        ..learn([
          [blk('Big title', size: 20), blk('Mid title', size: 14), body],
        ]);
      final marks = d2.marksFor([
        blk('2.1 Data', size: 12, weight: 700),
        blk('Big', size: 20),
        blk('Mid', size: 14),
        blk('Huge', size: 30),
        blk('3.4.2 Detail', size: 12, weight: 700),
        body,
      ]);
      expect([for (final m in marks) m?.level], [2, 1, 2, 1, 3, null]);
    });

    test('never headings: captions, contents lines, numbers, sentences, '
        'long or many-line blocks, list items and table rows', () {
      final marks = d.marksFor([
        blk('Figure 3: Results by year', size: 16),
        blk('Table 2 Summary', size: 16),
        blk('Introduction ........ 4', size: 16),
        blk('42', size: 16),
        blk('iv', size: 16),
        blk('This ends with a full stop.', size: 16),
        blk('Ends with a colon:', size: 16),
        blk(List.filled(16, 'word').join(' '), size: 16),
        blk('Three lines', size: 16, lines: 3),
        blk('A list item', size: 16, kind: BlockKind.listItem),
        blk('A row, cells', size: 16, kind: BlockKind.tableRow),
        blk('Same size, not bold'),
        blk('A _ C _ E', size: 16),
        blk('B D', size: 16),
        blk('<s> A B C D', size: 16),
      ]);
      expect(marks, everyElement(isNull));
    });

    test('an unnumbered heading takes the level of numbered ones its size', () {
      final d2 = HeadingDetector()
        ..learn([
          [blk('Paper title', size: 20), blk('1 Intro', size: 14), body],
        ]);
      final marks = d2.marksFor([
        blk('1 Introduction', size: 14),
        blk('2.1 Data', size: 12, weight: 700),
        blk('References', size: 14),
        blk('Appendix notes', size: 12, weight: 700),
        body,
      ]);
      expect([for (final m in marks) m?.level], [1, 2, 1, 2, null]);
    });

    group('tuning rules (2026-12-03)', () {
      HeadingDetector paper() => HeadingDetector()
        ..learn([
          [
            blk('A Paper Title Here', size: 15, weight: 700),
            blk('Author One Author Two', size: 12, weight: 700),
            blk('Abstract', size: 12, weight: 700),
            body,
            blk('1 Introduction', size: 12, weight: 700),
            body,
            blk('2 Method', size: 12, weight: 700),
            body,
            blk('2.1 Data', size: 11, weight: 700),
            body,
          ],
        ]);

      test('front matter before the first numbered or named heading is not '
          'a section', () {
        final d = paper();
        final marks = d.marksFor([
          blk('A Paper Title Here', size: 15, weight: 700),
          blk('Author One Author Two', size: 12, weight: 700),
          blk('Abstract', size: 12, weight: 700),
          body,
          blk('1 Introduction', size: 12, weight: 700),
          body,
        ], learning: true);
        expect(titles(marks), [
          null,
          null,
          'Abstract',
          null,
          '1 Introduction',
          null,
        ]);
        expect(marks[2]?.level, 1); // named: top level
      });

      test('a bold first line whose sentence carries on is not a heading', () {
        final d = paper();
        final marks = d.marksFor([
          blk('1 Introduction', size: 12, weight: 700),
          blk('Input Representations To make BERT', size: 12, weight: 700),
          blk('handle a variety of tasks, the input is…'),
        ]);
        expect(titles(marks), ['1 Introduction', null, null]);
      });

      test('round 3: numbered headings stand whatever follows; unnumbered '
          'fragments do not', () {
        final d = paper();
        final marks = d.marksFor([
          blk('4.3 Results', size: 11, weight: 700),
          blk('the other column starts here in lower case'),
          blk('4 Evaluation - Semantic Textual', size: 12, weight: 700),
          blk('Similarity', size: 12, weight: 700), // its second line
          blk('strategy', size: 12, weight: 700),
          blk('Convergences of Uniform and', size: 12, weight: 700),
          blk('Alpha, Beta, Gamma', size: 12, weight: 700),
          blk('A.2 Pre-training Procedure', size: 11, weight: 700),
          body,
        ]);
        expect(titles(marks), [
          '4.3 Results',
          null,
          '4 Evaluation - Semantic Textual',
          null,
          null,
          null,
          null,
          'A.2 Pre-training Procedure',
          null,
        ]);
        expect(marks[7]?.level, 2);
      });

      test('round 4: unnumbered headings among numbered ones are short and '
          'plain', () {
        final d = paper();
        final marks = d.marksFor([
          blk('2 Method', size: 12, weight: 700),
          blk('Strategy', size: 12, weight: 700),
          blk(
            'Left-to-right pre-training improves generation Recent work has '
            'shown that downstream performance can',
            size: 12,
            weight: 700,
          ),
          blk('SQuAD 1.1 SQuAD 2.0', size: 12, weight: 700),
          blk('Did you run computational experiments?', size: 12, weight: 700),
          blk('Responsible NLP Checklist', size: 12, weight: 700),
          body,
        ]);
        expect(titles(marks), [
          '2 Method',
          null,
          null,
          null,
          null,
          'Responsible NLP Checklist',
          null,
        ]);
      });

      test('a run-in lead with its sentence is not a heading', () {
        final d = paper();
        final marks = d.marksFor([
          blk('Soft-removal function. During training', weight: 700),
          body,
        ]);
        expect(marks.first, isNull);
      });

      test('in a numbered document, other sizes are table and figure text', () {
        final d = paper();
        final marks = d.marksFor([
          blk('2 Method', size: 12, weight: 700),
          blk('Bidirectional Encoder', size: 14),
          blk('Model Accuracy', size: 9, weight: 700),
          blk('Broader Impact', size: 9, weight: 700), // named: allowed
          blk('Unnumbered Same Size', size: 12, weight: 700),
          body,
        ]);
        expect(titles(marks), [
          '2 Method',
          null,
          null,
          'Broader Impact',
          'Unnumbered Same Size',
          null,
        ]);
      });
    });

    test('a numbered heading keeps its own dot: "2." is allowed', () {
      final marks = d.marksFor([blk('2.', size: 16), body]);
      // "2." alone has no letters: not a heading.
      expect(marks.first, isNull);
      final m2 = d.marksFor([blk('2. Methods', size: 16)]);
      expect(m2.single?.level, 1);
    });

    test('running text found after the learning pages', () {
      for (var i = 0; i < 2; i++) {
        d.marksFor([blk('Late Header', size: 16, top: 10), body]);
      }
      final third = d.marksFor([blk('Late Header', size: 16, top: 10), body]);
      expect(third.first, isNull);
    });

    test('a section title repeated at the top of a later page is not new', () {
      expect(d.marksFor([blk('Chapter Two', size: 16)]).single, isNotNull);
      final again = d.marksFor([blk('Chapter Two', size: 16, top: 15), body]);
      expect(again.first, isNull);
    });
  });

  group('D2: outline matching', () {
    test('usable only with 2 or more entries in the document', () {
      expect(
        OutlineMarker([const OutlineEntry('Cover', 1, 0)], 5).usable,
        isFalse,
      );
      final m = OutlineMarker([
        const OutlineEntry('One', 1, 0),
        const OutlineEntry('Outside', 1, 9),
        const OutlineEntry('Two', 1, 2),
        const OutlineEntry('Two', 1, 2), // duplicate
        const OutlineEntry('Back', 1, 1), // out of order
        const OutlineEntry('Deep', 4, 2),
      ], 5);
      expect(m.entries.map((e) => e.title), ['One', 'Two']);
      expect(m.usable, isTrue);
    });

    test('the matching block on the target page is marked, as a heading', () {
      final m = OutlineMarker([
        const OutlineEntry('1 Introduction', 1, 0),
        const OutlineEntry('1.1 Scope', 2, 0),
        const OutlineEntry('Getting started with the tool', 1, 1),
      ], 3);
      final p0 = m.marksFor(0, [
        'Report title',
        '1 Introduction',
        'Text.',
        '1.1 Scope',
        'More text.',
      ]);
      expect(titles(p0), [null, '1 Introduction', null, '1.1 Scope', null]);
      expect(m.headings, [false, true, false, true, false]);
      expect([for (final x in p0) x?.level], [null, 1, null, 2, null]);
      // Title differs from the heading: the first block is marked, not a
      // heading.
      final p1 = m.marksFor(1, ['Chapter 2: Using it', 'Text.']);
      expect(titles(p1), ['Getting started with the tool', null]);
      expect(m.headings, [false, false]);
    });

    test('an entry on a page without text waits for the next page', () {
      final m = OutlineMarker([
        const OutlineEntry('Cover', 1, 0),
        const OutlineEntry('Part One', 1, 1),
      ], 3);
      expect(m.marksFor(0, []), isEmpty);
      final p1 = m.marksFor(1, ['Part One', 'Text.']);
      expect(titles(p1), ['Cover', 'Part One']);
    });
  });
}
