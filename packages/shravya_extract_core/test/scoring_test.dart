import 'package:test/test.dart';

import 'package:shravya_extract_core/corpus.dart';

void main() {
  test('lcsLength', () {
    expect(lcsLength('abcde', 'ace'), 3);
    expect(lcsLength('', 'abc'), 0);
    expect(lcsLength('same', 'same'), 4);
  });

  test('completeness ignores case and extra whitespace', () {
    expect(completeness('Hello   World', 'hello world'), 1.0);
    expect(completeness('abcd', 'ab'), 0.5);
    expect(completeness('', 'anything'), 1.0);
  });

  test('completeness tolerates extra extracted text around it', () {
    expect(completeness('core text', 'header core text footer 12'), 1.0);
  });

  test('reading order passes when paragraphs appear in order', () {
    expect(
      readingOrderOk([
        'First paragraph here.',
        'Second one follows.',
      ], 'First paragraph here.\nSecond one follows.'),
      isTrue,
    );
  });

  test('reading order fails when columns are interleaved', () {
    expect(
      readingOrderOk([
        'Left column text.',
        'Right column text.',
      ], 'Right column text.\nLeft column text.'),
      isFalse,
    );
  });

  test('reading order ignores paragraphs that are missing', () {
    expect(
      readingOrderOk(['A one.', 'Missing.', 'C three.'], 'a one. c three.'),
      isTrue,
    );
  });

  test('repeated paragraphs are matched in turn', () {
    expect(
      readingOrderOk([
        'Same title',
        'First body.',
        'Same title',
        'Second body.',
      ], 'Same title\nFirst body.\nSame title\nSecond body.'),
      isTrue,
    );
  });

  test('scorePage: page, order and label', () {
    final s = scorePage(
      page: 3,
      columns: 1,
      paragraphs: ['Alpha beta.', 'Gamma delta.'],
      expectedLabel: 'ii',
      extractedText: 'Alpha beta.\nGamma delta.',
      extractedLabel: 'ii',
    );
    expect(s.pageOk, isTrue);
    expect(s.orderOk, isTrue);
    expect(s.labelOk, isTrue);
  });

  test('scorePage: text on the wrong page fails pageOk', () {
    final s = scorePage(
      page: 4,
      columns: 1,
      paragraphs: ['This belongs on page four.'],
      expectedLabel: null,
      extractedText: 'Something else entirely.',
      extractedLabel: null,
    );
    expect(s.pageOk, isFalse);
  });

  test('scorePage: letters scattered over a long wrong page fail pageOk', () {
    // Every letter of the expected sentence appears, in order, somewhere in
    // this other page's text, so completeness alone would pass it.
    const other =
        'The annual report covers spending, income and staff. Grants were '
        'paid on time and every office met its targets. Our main task is to '
        'help people find work, and we did that in all regions this year.';
    const expected = 'The task was done.';
    expect(completeness(expected, other), greaterThanOrEqualTo(0.9));
    final s = scorePage(
      page: 7,
      columns: 1,
      paragraphs: [expected],
      expectedLabel: null,
      extractedText: other,
      extractedLabel: null,
    );
    expect(s.pageOk, isFalse);
    expect((s.paragraphsFound, s.paragraphs), (0, 1));
  });

  test('startsOnPage: words on the page; spacing, punctuation and order '
      'ignored', () {
    expect(
      startsOnPage(
        'World resources:7 Dimension stone',
        'NA World resources: 7 Dimension stone',
      ),
      isTrue,
    );
    expect(
      startsOnPage(
        r'$10,860 or less, two-thirds of your',
        r'... $10,860 or less two-thirds of your',
      ),
      isTrue,
    );
    expect(
      startsOnPage(
        'मुख्य द्वार (दरवाज़ा) भी',
        'हैं। मुख्य द्वा र (दरवा ज़ा ) भी',
      ),
      isTrue,
    );
    expect(
      startsOnPage(
        'NASA Centers and Installations',
        'for NASA Centers and Plum Installations Brook',
      ),
      isTrue, // interleaved: an order question, scored by readingOrderOk
    );
  });
}
