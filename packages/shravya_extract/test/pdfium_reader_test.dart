import 'dart:io';

import 'package:shravya_extract/shravya_extract.dart';
import 'package:test/test.dart';

import 'support/pdf_fixtures.dart';

void main() {
  late Directory tmp;
  late PdfFixtures fx;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('shravya_reader_');
    fx = PdfFixtures(tmp);
  });
  tearDownAll(() => tmp.delete(recursive: true));

  PdfiumReader open(String path) {
    final r = PdfiumReader.open(path);
    addTearDown(r.close);
    return r;
  }

  group('C1 characters and page geometry', () {
    test('reads text from every page', () async {
      final r = open(await fx.numberedPages(3));
      expect(r.pageCount, 3);
      for (var i = 0; i < 3; i++) {
        expect(r.text(i), contains('This is page ${i + 1}.'));
      }
    });

    test(
      'display coordinates: top-left origin, y down, inside the page',
      () async {
        final r = open(await fx.headingAndBody());
        final page = r.page(0);
        expect(page.rotation, 0);
        final drawn = page.chars.where((c) => !c.generated && !c.isSpace);
        for (final c in drawn) {
          expect(c.box.right, greaterThan(c.box.left));
          expect(c.box.bottom, greaterThan(c.box.top));
          expect(page.width > 0 && c.box.right <= page.width, isTrue);
        }
        // The heading is drawn above the body: smaller y.
        final h = drawn.firstWhere((c) => c.code == 'H'.codeUnitAt(0));
        final b = drawn.firstWhere((c) => c.code == 'B'.codeUnitAt(0));
        expect(h.box.top, lessThan(b.box.top));
      },
    );

    test('font size and weight distinguish heading from body', () async {
      final page = open(await fx.headingAndBody()).page(0);
      final h = page.chars.firstWhere((c) => c.code == 'H'.codeUnitAt(0));
      final b = page.chars.firstWhere((c) => c.code == 'B'.codeUnitAt(0));
      expect(h.fontSize, closeTo(24, 0.5));
      expect(b.fontSize, closeTo(12, 0.5));
      expect(h.fontWeight, greaterThanOrEqualTo(b.fontWeight));
      expect(h.renderMode, RenderMode.fill);
      expect(h.alpha, 255);
    });

    test(
      'a 90 degree page swaps width and height, and text runs down',
      () async {
        final page = open(await fx.rotated90()).page(0);
        expect(page.rotation, 1);
        expect(page.width, greaterThan(page.height)); // A4 shown landscape
        final drawn = page.chars
            .where((c) => !c.generated && !c.isSpace)
            .toList();
        expect(String.fromCharCodes(drawn.map((c) => c.code)), 'Rotatedline');
        // Horizontal in page space becomes vertical on screen after /Rotate 90.
        for (var i = 1; i < drawn.length; i++) {
          expect(drawn[i].box.centerY, greaterThan(drawn[i - 1].box.centerY));
        }
      },
    );

    test('filled black rectangle is reported as a background', () async {
      final page = open(await fx.visibility()).page(0);
      expect(page.backgrounds, isNotEmpty);
    });
  });

  group('plausibleFontSize', () {
    test('keeps a sensible reported size', () {
      expect(plausibleFontSize(12, 13.5), 12);
    });
    test('replaces a size of 1 scaled up by the text matrix', () {
      expect(plausibleFontSize(1, 13.5), 13.5);
    });
    test('replaces a size far above the box height', () {
      expect(plausibleFontSize(40, 12), 12);
    });
    test('falls back to the reported size without a loose box', () {
      expect(plausibleFontSize(9, 0), 9);
    });
  });

  group('C2 document info', () {
    test('page labels follow the PDF: none, i, ii, 1, 2', () async {
      final r = open(await fx.labelled());
      expect(
        [for (var i = 0; i < 5; i++) r.pageLabel(i)],
        [null, 'i', 'ii', '1', '2'],
      );
    });

    test('no page labels gives null', () async {
      expect(open(await fx.numberedPages(2)).pageLabel(0), isNull);
    });

    test('metadata title', () async {
      expect(
        open(await fx.headingAndBody()).metaText('Title'),
        'Shravya fixture title',
      );
      expect(open(await fx.numberedPages(1)).metaText('Title'), isNull);
    });

    test('form type is 0 for a plain PDF', () async {
      expect(open(await fx.numberedPages(1)).formType, 0);
    });
  });

  group('C3 errors', () {
    Matcher code(String c) =>
        throwsA(isA<ExtractionException>().having((e) => e.code, 'code', c));

    test('not a PDF is corrupted', () async {
      final path = await fx.notAPdf();
      expect(
        () => openForExtraction(path, const ExtractionOptions()),
        code(ExtractionErrors.corrupted),
      );
    });

    test('truncated PDF is corrupted', () async {
      final path = await fx.truncated();
      expect(
        () => openForExtraction(path, const ExtractionOptions()),
        code(ExtractionErrors.corrupted),
      );
    });

    test('missing file is corrupted', () {
      expect(
        () => openForExtraction(
          '${tmp.path}/missing.pdf',
          const ExtractionOptions(),
        ),
        code(ExtractionErrors.corrupted),
      );
    });

    test('over the byte limit is tooLarge, checked before opening', () async {
      final path = await fx.notAPdf(); // not a PDF: proves PDFium never ran
      expect(
        () => openForExtraction(path, const ExtractionOptions(maxBytes: 4)),
        code(ExtractionErrors.tooLarge),
      );
    });

    test('over the page limit is tooLarge', () async {
      final path = await fx.numberedPages(3);
      expect(
        () => openForExtraction(path, const ExtractionOptions(maxPages: 2)),
        code(ExtractionErrors.tooLarge),
      );
    });

    test('PDFium error codes map to spec 7 codes', () {
      expect(openErrorToException(4).code, ExtractionErrors.encrypted);
      expect(openErrorToException(5).code, ExtractionErrors.unsupported);
      expect(openErrorToException(3).code, ExtractionErrors.corrupted);
      expect(openErrorToException(2).code, ExtractionErrors.corrupted);
      expect(openErrorToException(6).code, ExtractionErrors.unsupported);
      // No reason kept (Windows "last error" reset): damaged.
      expect(openErrorToException(0).code, ExtractionErrors.corrupted);
    });

    test('a valid PDF opens', () async {
      final r = openForExtraction(
        await fx.numberedPages(2),
        const ExtractionOptions(),
      );
      addTearDown(r.close);
      expect(r.pageCount, 2);
    });
  });

  group('C4 filters on a real PDF', () {
    test('keeps what a reader sees, drops what they do not', () async {
      final page = open(await fx.visibility()).page(0);
      final f = filterChars(page);
      final text = String.fromCharCodes(f.chars.map((c) => c.code));
      expect(text, contains('Visible'));
      expect(text, contains('Inverse'));
      expect(text, isNot(contains('Hidden')));
      expect(text, isNot(contains('Ghost')));
      expect(text, isNot(contains('Outside')));
      expect(RegExp('Bold').allMatches(text), hasLength(1));
      expect(f.invisible, 6);
      expect(f.whiteOnNothing, 5);
      expect(f.offPage, 7);
      // PDFium's own text layer already merges a glyph drawn twice in the
      // same place, so our filter usually finds none here. It stays as a
      // safety net, covered by char_filter_test.dart.
      expect(f.duplicates, anyOf(0, 4));
    });
  });
}
