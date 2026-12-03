import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';
import 'package:test/test.dart';

import 'support/txt_builder.dart';

const _validating = ExtractionOptions(validateOutput: true);

String temp(List<int> bytes, {String name = 'notes.txt'}) {
  final dir = Directory.systemTemp.createTempSync('shravya_txt_');
  addTearDown(() => dir.deleteSync(recursive: true));
  return (File('${dir.path}/$name')..writeAsBytesSync(bytes)).path;
}

ExtractionInput input(String path, {String name = 'notes.txt'}) =>
    ExtractionInput(
      path: path,
      fileName: name,
      documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
    );

Future<(TxtExtractionResult, RecordingSink)> extractTxt(
  List<int> bytes, {
  ExtractionOptions options = _validating,
  VirtualPageSettings pages = const VirtualPageSettings(),
}) async {
  final sink = RecordingSink();
  final r = await TxtExtractor(
    clock: () => DateTime.utc(2026, 12, 2),
    pages: pages,
  ).extract(input(temp(bytes)), sink, options: options);
  return (r, sink);
}

List<Block> blocks(RecordingSink s) => [for (final c in s.chunks) ...c.blocks];

Future<void> expectCode(
  List<int> bytes,
  String code, {
  ExtractionOptions options = _validating,
}) async {
  final sink = RecordingSink();
  await expectLater(
    const TxtExtractor().extract(input(temp(bytes)), sink, options: options),
    throwsA(isA<ExtractionException>().having((e) => e.code, 'code', code)),
  );
  expect(sink.events.last, 'abort');
}

/// About [words] words of English prose in paragraphs of 5 sentences.
String prose(int words) {
  const s = 'The river ran quietly past the old mill and into the town.';
  final sentences = (words / 12).ceil();
  final b = StringBuffer();
  for (var i = 0; i < sentences; i++) {
    b.write(s);
    b.write(i % 5 == 4 ? '\n\n' : ' ');
  }
  return b.toString();
}

void main() {
  group('the extractor', () {
    test(
      'AC1, AC2: implements the interface; valid map, virtual pages',
      () async {
        expect(const TxtExtractor(), isA<Extractor>());
        final (r, sink) = await extractTxt(utf8.encode(prose(2000)));
        expect(r.manifest.pageKind, PageKind.virtual);
        expect(r.manifest.source.format, SourceFormat.txt);
        expect(r.manifest.title, 'notes');
        expect(r.manifest.language, 'en');
        expect(r.manifest.extractor.name, 'shravya-txt');
        expect(r.manifest.totals.pages, inInclusiveRange(5, 6));
        expect(r.manifest.pages.every((p) => p.label == null), isTrue);
        expect(
          blocks(sink).every((b) => b.kind == BlockKind.paragraph),
          isTrue,
        );
        expect(r.encoding, TxtEncoding.utf8);
        expect(r.mode, ParagraphMode.blankLines);
      },
    );

    test('AC3: every encoding gives the same blocks', () async {
      final text = '${prose(600)}\n\nCafé “quotes” – £5.';
      final (_, ref) = await extractTxt(utf8.encode(text));
      for (final e in TxtEncoding.values) {
        for (final bom in [false, true]) {
          if (e == TxtEncoding.windows1252 && bom) continue;
          final (r, sink) = await extractTxt(
            txtBytes(text, encoding: e, bom: bom, newline: '\r\n'),
          );
          expect(r.encoding, e);
          expect(r.hadBom, bom);
          expect(
            blocks(sink).map((b) => b.text),
            blocks(ref).map((b) => b.text),
            reason: '${e.name} bom: $bom',
          );
        }
      }
    });

    test('AC3: Hindi in UTF-8 and UTF-16', () async {
      final text = List.filled(100, 'यह एक छोटा वाक्य है।').join(' ');
      for (final e in [TxtEncoding.utf8, TxtEncoding.utf16le]) {
        final (r, sink) = await extractTxt(txtBytes(text, encoding: e));
        expect(r.manifest.language, 'hi');
        expect(blocks(sink).first.text, startsWith('यह एक छोटा वाक्य है।'));
      }
    });

    test('AC4: blank lines, or one paragraph per line', () async {
      final (_, a) = await extractTxt(
        utf8.encode('Line one\nline two.\n\nNext paragraph.'),
      );
      expect(blocks(a).map((b) => b.text), [
        'Line one line two.',
        'Next paragraph.',
      ]);
      final (r, b) = await extractTxt(utf8.encode('First.\nSecond.\nThird.'));
      expect(r.mode, ParagraphMode.lines);
      expect(blocks(b).map((b) => b.text), ['First.', 'Second.', 'Third.']);
    });

    test('AC5, AC6: about 400 words a page, split at sentence ends', () async {
      final long = List.filled(
        250,
        'A sentence of exactly eight words in here.',
      ).join(' ');
      final (r, sink) = await extractTxt(utf8.encode(long));
      final pages = r.manifest.pages;
      expect(pages.length, 5);
      for (final p in pages.take(4)) {
        final b = blocks(sink).where((b) => b.page == p.n).single;
        expect(b.text.split(' ').length, 400);
        expect(b.text, endsWith('.'));
        expect(b.continues, isTrue);
      }
      expect(blocks(sink).last.continues, isFalse);
    });

    test('AC5: the page size is a setting', () async {
      final (r, _) = await extractTxt(
        utf8.encode(prose(2000)),
        pages: const VirtualPageSettings(
          targetWords: 100,
          closeEnoughWords: 80,
          maxWords: 200,
        ),
      );
      expect(r.manifest.totals.pages, greaterThan(15));
    });

    test('AC7: the same file gives the same output', () async {
      final bytes = utf8.encode(prose(5000));
      final (r1, s1) = await extractTxt(bytes);
      final (r2, s2) = await extractTxt(bytes);
      expect(
        jsonEncode(r1.manifest.toJson()),
        jsonEncode(r2.manifest.toJson()),
      );
      expect(
        jsonEncode([for (final c in s1.chunks) c.toJson()]),
        jsonEncode([for (final c in s2.chunks) c.toJson()]),
      );
    });

    test('an empty file has one page without text', () async {
      for (final text in ['', '  \n\n\t\n']) {
        final (r, sink) = await extractTxt(utf8.encode(text));
        expect(r.manifest.totals.pages, 1);
        expect(r.manifest.pages.single.hasText, isFalse);
        expect(blocks(sink), isEmpty);
        // ST-07 D2: nothing to read.
        expect(r.manifest.pages.single.content, PageContent.blank);
        expect(r.verdict.kind, VerdictKind.empty, reason: jsonEncode(text));
        expect(r.report.readableWords, 0);
      }
    });

    test('a Hindi file cut off mid-character still reads (ST-07 E3)', () async {
      final bytes = utf8.encode('यह एक छोटा वाक्य है। ' * 50);
      final (r, sink) = await extractTxt(bytes.sublist(0, bytes.length - 2));
      expect(r.verdict.kind, VerdictKind.readable);
      expect(blocks(sink).single.text, endsWith('यह एक छोटा वाक्य है'));
    });

    test('a text file: every page is text, readable (ST-07 D2)', () async {
      final (r, _) = await extractTxt(utf8.encode(prose(3000)));
      expect(r.manifest.totals.pages, greaterThan(1));
      expect({for (final p in r.manifest.pages) p.content}, {PageContent.text});
      expect(r.verdict.kind, VerdictKind.readable);
      expect(r.report.readableWords, greaterThan(2900));
    });
  });

  group('ST-05: chapter lines become sections', () {
    test('chapter lines in a book; everything else is not', () async {
      final text = [
        'A Tale',
        'Preface text before any chapter.',
        'CHAPTER I.',
        prose(300),
        'Chapters are long. This line is not a chapter.',
        'Chapter 12 The End',
        prose(300),
        'PART TWO',
        'अध्याय ४',
        'यह एक छोटा वाक्य है।',
      ].join('\n\n');
      final (r, sink) = await extractTxt(utf8.encode(text));
      expect(
        [for (final s in r.manifest.sections) (s.title, s.level)],
        [('CHAPTER I.', 1), ('Chapter 12 The End', 1), ('अध्याय ४', 1)],
      );
      expect(r.sectionSource, SectionSource.chapterLines);
      final b = blocks(sink);
      final first = b.firstWhere((x) => x.text == 'CHAPTER I.');
      expect(first.kind, BlockKind.heading);
      expect(first.section, 's1');
      expect(b.first.section, isNull); // 'A Tale', before any chapter
      expect(b.firstWhere((x) => x.text == 'PART TWO').section, 's2');
      expect(b.last.section, 's3');
    });

    test('a chapter line in line mode', () async {
      final (r, _) = await extractTxt(
        utf8.encode('Intro.\nCHAPTER 1\nText one.\nCHAPTER 2\nText two.'),
      );
      expect(r.mode, ParagraphMode.lines);
      expect(r.manifest.sections.map((s) => s.title), [
        'CHAPTER 1',
        'CHAPTER 2',
      ]);
    });

    test('a chapter line that ends a page on its full stop', () async {
      // 400 words, then "CHAPTER II." right as the page fills.
      final text =
          '${List.filled(399, 'word').join(' ')} end.\n\nCHAPTER II.\n\n${prose(100)}';
      final (r, sink) = await extractTxt(utf8.encode(text));
      expect(r.manifest.sections.single.title, 'CHAPTER II.');
      final ch = blocks(sink).firstWhere((x) => x.text == 'CHAPTER II.');
      expect(ch.kind, BlockKind.heading);
      expect(ch.continues, isFalse);
    });

    test('no chapter lines: no sections', () async {
      final (r, sink) = await extractTxt(utf8.encode(prose(1000)));
      expect(r.manifest.hasSections, isFalse);
      expect(r.manifest.totals.sections, 0);
      expect(r.sectionSource, SectionSource.none);
      expect(blocks(sink).every((b) => b.section == null), isTrue);
    });
  });

  group('ST-06 D1: page-number lines', () {
    test(
      '"Page 12" and "- 13 -" lines are page numbers, kept in the map',
      () async {
        final (r, sink) = await extractTxt(
          utf8.encode(
            'First paragraph of text.\n\nPage 12\n\nSecond paragraph.\n\n'
            '- 13 -\n\nChapter 12\n\nThird paragraph.',
          ),
        );
        final role = {for (final b in blocks(sink)) b.text: b.role};
        expect(role['Page 12'], BlockRole.pageNumber);
        expect(role['- 13 -'], BlockRole.pageNumber);
        expect(role['First paragraph of text.'], BlockRole.body);
        expect(
          role['Chapter 12'],
          BlockRole.body,
        ); // a chapter line, not a page
        expect(r.manifest.sections.map((s) => s.title), ['Chapter 12']);
      },
    );

    test('page-number lines between contents entries keep them a contents '
        'list', () async {
      final (r, _) = await extractTxt(
        utf8.encode(
          'CONTENTS\n\nCHAPTER I.\n\n1\n\nCHAPTER II.\n\n9\n\n'
          'A short preface comes first.\n\nCHAPTER I.\n\nIt was a dark night.',
        ),
      );
      expect(r.manifest.sections.map((s) => s.title), ['CHAPTER I.']);
    });
  });

  group('AC11: every error code', () {
    test('txt.encoding', () {
      return expectCode([
        ...utf8.encode('Text '),
        0x81,
        0xC0,
      ], ExtractionErrors.txtEncoding);
    });

    test('txt.unsupported: a PNG renamed to .txt', () {
      return expectCode([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, //
        ...utf8.encode('IHDR'),
      ], ExtractionErrors.txtUnsupported);
    });

    test('txt.tooLarge: over the byte limit', () {
      return expectCode(
        utf8.encode(prose(100)),
        ExtractionErrors.txtTooLarge,
        options: const ExtractionOptions(maxBytes: 100),
      );
    });

    test('txt.tooLarge: over the page limit', () {
      return expectCode(
        utf8.encode(prose(5000)),
        ExtractionErrors.txtTooLarge,
        options: const ExtractionOptions(maxPages: 5),
      );
    });

    test('extract.cancelled before the first page', () async {
      final sink = RecordingSink();
      await expectLater(
        const TxtExtractor().extract(
          input(temp(utf8.encode(prose(100)))),
          sink,
          cancel: CancelToken()..cancel(),
        ),
        throwsA(
          isA<ExtractionException>().having(
            (e) => e.code,
            'code',
            ExtractionErrors.cancelled,
          ),
        ),
      );
      expect(sink.events.last, 'abort');
    });
  });

  group('streaming, progress and the isolate (F3)', () {
    late String path;
    setUpAll(() {
      final dir = Directory.systemTemp.createTempSync('shravya_txt_big_');
      path = '${dir.path}/big.txt';
      File(path).writeAsStringSync(prose(500000));
    });
    tearDownAll(() => File(path).parent.deleteSync(recursive: true));

    test('500,000 words: chunks of 20 in order, progress to the end', () async {
      final progress = <ExtractionProgress>[];
      final sink = RecordingSink();
      final r = await const TxtExtractor().extract(
        input(path),
        sink,
        options: _validating,
        onProgress: progress.add,
      );
      final n = r.manifest.totals.pages;
      expect(n, inInclusiveRange(1250, 1430)); // 350 to 400 words a page
      expect(r.manifest.totals.words, inInclusiveRange(500000, 500100));
      final chunks = (n / 20).ceil();
      expect(sink.events, [
        for (var i = 1; i <= chunks; i++) 'chunk $i',
        'complete',
      ]);
      expect(progress.last.page, n);
      expect(progress.last.pageCount, n);
      for (final p in progress) {
        expect(p.pageCount, greaterThanOrEqualTo(p.page));
      }
    });

    test('runs in the background isolate, and cancels within 1 s', () async {
      final runner = IsolateExtractor(txtFactory);
      addTearDown(runner.close);

      final r = await runner.extract(input(path), RecordingSink());
      expect(r.manifest.totals.pages, greaterThan(1200));

      final cancel = CancelToken();
      final sink = RecordingSink();
      final job = runner.extract(
        input(path),
        sink,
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
      expect(sink.events.last, 'abort');
    });
  });
}

/// Top level, so it can be sent to the worker isolate.
Extractor txtFactory() => const TxtExtractor();
