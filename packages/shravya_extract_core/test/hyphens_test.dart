import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

void main() {
  group('B1: isPageNumber', () {
    const yes = [
      '12',
      'xii',
      'XIV',
      '१२',
      'Page 12',
      'PAGE 3',
      'page 12 of 120',
      'Page 12 / 120',
      'Pg. 4',
      'p. 7',
      '12 of 120',
      '12 / 120',
      '- 12 -',
      '– 12 –',
      '— xii —',
      '[12]',
      '(12)',
      'पृष्ठ 5',
      '  7  ',
    ];
    const no = [
      '2024 Annual Report',
      'Page 12 shows the results',
      'Chapter 12',
      'Section 3',
      'Introduction',
      '12.5',
      'Table 2',
      '',
      'Mix 12',
      'page',
      'I am',
    ];
    for (final t in yes) {
      test('"$t" is a page number', () => expect(isPageNumber(t), isTrue));
    }
    for (final t in no) {
      test('"$t" is not', () => expect(isPageNumber(t), isFalse));
    }
  });

  group('B2: joinLines', () {
    const cases = <List<String>, String>{
      ['A long docu-', 'ment here.']: 'A long document here.',
      ['the non-', 'English words']: 'the non-English words',
      ['COVID-', '19 cases']: 'COVID-19 cases',
      ['send an e-', 'mail now']: 'send an e-mail now',
      ['a soft hy­', 'phen']: 'a soft hyphen',
      ['a dash -', 'then more']: 'a dash - then more',
      ['plain line', 'next line']: 'plain line next line',
      ['ends with-', '']: 'ends with-',
      ['one']: 'one',
      ['A long docu- ', '  ment here. ']: 'A long document here.',
      ['', 'first line', '  ', 'second']: 'first line second',
    };
    for (final MapEntry(key: lines, value: want) in cases.entries) {
      test('$lines', () => expect(joinLines(lines), want));
    }
    test("PDFium's line-end hyphen (U+0002) counts as a hyphen", () {
      expect(
        joinLines(['a long docu\u0002', 'ment here']),
        'a long document here',
      );
      expect(joinAcrossPages('we wrote the agree\u0002', 'ment was signed.'), (
        'we wrote the agreement',
        'was signed.',
      ));
    });

    test('a 5,000-line block takes well under a second', () {
      final lines = [for (var i = 0; i < 5000; i++) 'line $i with some words'];
      final sw = Stopwatch()..start();
      expect(joinLines(lines), startsWith('line 0 with some words line 1'));
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });

    test('Hindi lines join with a space', () {
      expect(joinLines(['यह एक', 'वाक्य है।']), 'यह एक वाक्य है।');
    });
  });

  group('B2: joinAcrossPages', () {
    test('the rest of the word moves back', () {
      expect(joinAcrossPages('the docu-', 'ment was signed.'), (
        'the document',
        'was signed.',
      ));
    });
    test('the next block emptied (only the fragment)', () {
      expect(joinAcrossPages('a docu-', 'ment'), ('a document', ''));
    });
    test('hyphen kept for a single letter before it', () {
      expect(joinAcrossPages('send an e-', 'mail soon'), (
        'send an e-mail',
        'soon',
      ));
    });
    test('not moved: the next page starts with a capital or a digit', () {
      expect(joinAcrossPages('the docu-', 'Ment heading'), isNull);
      expect(joinAcrossPages('COVID-', '19 cases'), isNull);
    });
    test('not moved: no line-end hyphen', () {
      expect(joinAcrossPages('a full stop.', 'next page'), isNull);
    });
  });
}
