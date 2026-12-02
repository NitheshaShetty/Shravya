import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_txt/src/paragraphs.dart';
import 'package:shravya_extract_txt/src/probe.dart';
import 'package:shravya_extract_txt/src/virtual_paginator.dart';
import 'package:test/test.dart';

/// Pages for [text] (lines split on \n), as lists of blocks.
List<List<PendingBlock<void>>> paginate(
  String text, {
  ParagraphMode mode = ParagraphMode.blankLines,
  VirtualPageSettings settings = const VirtualPageSettings(),
}) {
  final pages = <List<PendingBlock<void>>>[];
  final p = VirtualPaginator(settings, mode, pages.add);
  final r = ParagraphReader(mode, p.add);
  for (final line in text.split('\n')) {
    r.addLine(line);
  }
  r.close();
  p.finish();
  return pages;
}

int words(List<PendingBlock<void>> page) =>
    page.fold(0, (n, b) => n + b.text.split(' ').length);

/// A sentence of [n] words, the last ending with [end].
String sentence(int n, {String end = '.', String word = 'word'}) =>
    '${List.filled(n, word).join(' ')}$end';

void main() {
  group('E1: whole paragraphs', () {
    test('100 paragraphs of 50 words: pages of 350 to 400 words', () {
      final text = List.filled(100, sentence(50)).join('\n\n');
      final pages = paginate(text);
      for (final page in pages.take(pages.length - 1)) {
        expect(words(page), inInclusiveRange(350, 400));
        expect(page.every((b) => !b.continues), isTrue);
      }
      expect(pages.fold(0, (n, p) => n + words(p)), 5000);
    });

    test('a paragraph ending on the target exactly does not continue', () {
      final text = '${sentence(400)}\n\n${sentence(10)}';
      final pages = paginate(text);
      expect(pages.map(words), [400, 10]);
      expect(pages.first.single.continues, isFalse);
    });
  });

  group('E2: a paragraph split at the closest sentence end', () {
    test('one 3,000-word paragraph', () {
      final text = List.filled(200, sentence(15)).join(' ');
      final pages = paginate(text);
      expect(pages.length, inInclusiveRange(7, 8));
      for (final page in pages.take(pages.length - 1)) {
        expect(words(page), inInclusiveRange(392, 408));
        expect(page.single.text, endsWith('.'));
        expect(page.single.continues, isTrue);
      }
      expect(pages.last.single.continues, isFalse);
    });

    test('Hindi splits after the danda', () {
      final text = List.filled(
        100,
        sentence(12, end: '।', word: 'शब्द'),
      ).join(' ');
      final pages = paginate(text);
      expect(pages.length, greaterThan(2));
      for (final page in pages.take(pages.length - 1)) {
        expect(page.single.text, endsWith('।'));
      }
    });

    test('the closest end wins, before or after the target', () {
      // Sentence ends at 390 and 440 words: 390 is closer to 400.
      final text = '${sentence(390)} ${sentence(50)} ${sentence(30)}';
      expect(paginate(text).map(words).first, 390);
      // Ends at 300 and 410: 410 is closer.
      final text2 = '${sentence(300)} ${sentence(110)} ${sentence(30)}';
      expect(paginate(text2).map(words).first, 410);
    });

    test('abbreviations are not sentence ends', () {
      final text = '${sentence(398, end: ' Dr.')} Rao ${sentence(100)}';
      // "Dr." is word 399; the first real end is at 500, inside maxWords.
      expect(paginate(text).map(words).first, 500);
    });
  });

  group('E3: line mode, forced breaks, form feeds, empty', () {
    test('line mode closes a page only after a line ending a sentence', () {
      // Lines of 10 words; a sentence ends every 3 lines.
      final lines = [
        for (var i = 0; i < 200; i++)
          i % 3 == 2 ? sentence(9) : sentence(10, end: ''),
      ];
      final pages = paginate(lines.join('\n'), mode: ParagraphMode.lines);
      for (final page in pages.take(pages.length - 1)) {
        expect(page.last.text, endsWith('.'));
        expect(page.last.continues, isFalse);
        expect(words(page), inInclusiveRange(350, 450));
      }
    });

    test('no punctuation: a break at a line break, or at 800 words', () {
      final wrapped = List.filled(200, sentence(10, end: '')).join('\n');
      final pages = paginate(wrapped);
      expect(
        pages.map(words).take(2),
        everyElement(inInclusiveRange(790, 800)),
      );
      expect(pages.first.single.continues, isTrue);

      final oneLine = sentence(2000, end: '');
      expect(paginate(oneLine).map(words), [800, 800, 400]);
    });

    test('a form feed closes the page; no empty pages', () {
      final text = '\f\n${sentence(20)}\n\f\f\n${sentence(30)}\n\f';
      expect(paginate(text).map(words), [20, 30]);
    });

    test('no words: one empty page', () {
      expect(paginate(''), [isEmpty]);
      expect(paginate('\n \n\f\n'), [isEmpty]);
    });

    test('a custom target of 100 words', () {
      final text = List.filled(50, sentence(20)).join('\n\n');
      final pages = paginate(
        text,
        settings: const VirtualPageSettings(
          targetWords: 100,
          closeEnoughWords: 80,
          maxWords: 200,
        ),
      );
      expect(pages.map(words).take(9), everyElement(inInclusiveRange(80, 100)));
    });
  });
}
