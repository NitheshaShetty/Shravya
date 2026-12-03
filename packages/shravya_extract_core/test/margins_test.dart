import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

/// A block on an 800-point page: [at] is `top`, `bottom` or `body`.
StyledBlock blk(String text, String at) {
  final top = switch (at) {
    'top' => 20.0,
    'bottom' => 770.0,
    _ => 300.0,
  };
  return StyledBlock(
    text: text,
    kind: BlockKind.paragraph,
    fontSize: 9,
    fontWeight: 400,
    lines: 1,
    top: top,
    bottom: top + 10,
    pageHeight: 800,
  );
}

const body = 'Ordinary body text of the page.';

/// Classifies [n] pages built by [page] in one call, and returns each
/// page's roles.
List<List<BlockRole>> run(int n, List<StyledBlock> Function(int i) page) =>
    MarginClassifier().classify([
      for (var i = 0; i < n; i++) (index: i, blocks: page(i)),
    ]);

const h = BlockRole.header, f = BlockRole.footer, b = BlockRole.body;
const pn = BlockRole.pageNumber;

void main() {
  group('C1: MarginClassifier', () {
    test('a header and a page number on every page', () {
      final r = run(
        5,
        (i) => [
          blk('Annual Report 2024', 'top'),
          blk(body, 'body'),
          blk('${i + 1}', 'bottom'),
        ],
      );
      for (final page in r) {
        expect(page, [h, b, pn]);
      }
    });

    test('a header on all pages but the first', () {
      final r = run(
        6,
        (i) => [if (i > 0) blk('Annual Report 2024', 'top'), blk(body, 'body')],
      );
      expect(r.first, [b]);
      for (final page in r.skip(1)) {
        expect(page, [h, b]);
      }
    });

    test('a chapter-changing header: each version on its own pages', () {
      final r = run(
        9,
        (i) => [
          blk(
            i < 4 ? 'Chapter One: Beginnings' : 'Chapter Two: Middles',
            'top',
          ),
          blk(body, 'body'),
        ],
      );
      for (final page in r) {
        expect(page.first, h);
      }
    });

    test('alternating left and right headers', () {
      final r = run(
        8,
        (i) => [
          blk(i.isEven ? 'The Book Title' : 'A Chapter Name', 'top'),
          blk(body, 'body'),
        ],
      );
      for (final page in r) {
        expect(page.first, h);
      }
    });

    test('a one-off note in the margin stays body', () {
      final r = run(
        5,
        (i) => [
          blk(body, 'body'),
          if (i == 2) blk('Note: figures are provisional.', 'bottom'),
        ],
      );
      expect(r[2], [b, b]);
    });

    test('a 2-page document: page numbers only', () {
      final r = run(
        2,
        (i) => [
          blk('My Report', 'top'),
          blk(body, 'body'),
          blk('Page ${i + 1}', 'bottom'),
        ],
      );
      for (final page in r) {
        expect(page, [b, b, pn]);
      }
    });

    test('a footer of a date and a page number is a footer', () {
      final r = run(
        4,
        (i) => [blk(body, 'body'), blk('March 2024 · Page ${i + 1}', 'bottom')],
      );
      for (final page in r) {
        expect(page, [b, f]);
      }
    });

    test('a header seen on few pages of a long stretch stays body', () {
      // Pages 0, 10 and 20 only: 3 pages over a stretch of 21.
      final r = run(
        21,
        (i) => [
          if (i % 10 == 0) blk('Occasional banner', 'top'),
          blk(body, 'body'),
        ],
      );
      expect(r[10].first, b);
    });

    test('a page number joined to a title is a footer, even alone', () {
      final r = run(
        2,
        (i) => [
          blk(body, 'body'),
          blk(
            i == 0 ? 'Saving spreadsheets | 103' : '104 | Getting Started 7.4',
            'bottom',
          ),
        ],
      );
      expect(r[0], [b, f]);
      expect(r[1], [b, f]);
    });

    test('several lone numbers at the foot are footnote markers, not page '
        'numbers', () {
      final r = run(
        1,
        (i) => [
          blk(body, 'body'),
          blk('5', 'bottom'),
          blk('6', 'bottom'),
          blk('7', 'bottom'),
        ],
      );
      expect(r.single, [b, b, b, b]);
    });

    test('chunk by chunk: earlier pages count', () {
      final c = MarginClassifier();
      c.classify([
        for (var i = 0; i < 3; i++)
          (index: i, blocks: [blk('Running Title', 'top')]),
      ]);
      final r = c.classify([
        (index: 3, blocks: [blk('Running Title', 'top')]),
      ]);
      expect(r.single, [h]);
    });
  });
}
