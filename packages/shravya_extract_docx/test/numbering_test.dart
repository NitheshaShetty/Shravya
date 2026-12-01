import 'package:shravya_extract_docx/src/numbering.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

Numbering numbering([String body = defaultNumbering]) =>
    Numbering.parse('<w:numbering xmlns:w="$wNs">$body</w:numbering>');

void main() {
  test('decimal items count up: 1. 2. 3.', () {
    final n = numbering();
    expect([n.label(1, 0), n.label(1, 0), n.label(1, 0)], ['1.', '2.', '3.']);
  });

  test('a sub-level uses both counters, and restarts under each parent', () {
    final n = numbering();
    expect(
      [
        n.label(1, 0),
        n.label(1, 1),
        n.label(1, 1),
        n.label(1, 0),
        n.label(1, 1),
      ],
      ['1.', '1.1.', '1.2.', '2.', '2.1.'],
    );
  });

  test('letters, roman numerals and bullets', () {
    final n = numbering();
    expect([n.label(3, 0), n.label(3, 0)], ['a)', 'b)']);
    expect(
      [n.label(4, 0), n.label(4, 0), n.label(4, 0), n.label(4, 0)],
      ['i.', 'ii.', 'iii.', 'iv.'],
    );
    expect(n.label(2, 0), '');
  });

  test('a list sharing the definition continues, unless it restarts', () {
    final n = numbering(
      '$defaultNumbering<w:num w:numId="6"><w:abstractNumId w:val="0"/></w:num>',
    );
    expect([n.label(1, 0), n.label(1, 0)], ['1.', '2.']);
    expect(n.label(6, 0), '3.'); // same abstract list, no override
    expect(n.label(5, 0), '1.'); // start override restarts the count
    expect(n.label(5, 0), '2.');
  });

  test('start values and unknown formats', () {
    final n = numbering(
      '<w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0"><w:start w:val="5"/>'
      '<w:numFmt w:val="decimal"/><w:lvlText w:val="Step %1:"/></w:lvl></w:abstractNum>'
      '<w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0">'
      '<w:numFmt w:val="chineseCounting"/><w:lvlText w:val="%1、"/></w:lvl></w:abstractNum>'
      '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
      '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>',
    );
    expect([n.label(1, 0), n.label(1, 0)], ['Step 5:', 'Step 6:']);
    expect(n.label(2, 0), '');
  });

  test('numId 0 and unknown IDs are not lists', () {
    final n = numbering();
    expect(n.isList(0), isFalse);
    expect(n.isList(99), isFalse);
    expect(n.isList(1), isTrue);
    expect(n.label(99, 0), '');
  });

  test('formatNumber', () {
    expect(formatNumber(27, 'lowerLetter'), 'aa');
    expect(formatNumber(14, 'upperRoman'), 'XIV');
    expect(formatNumber(7, 'decimalZero'), '07');
    expect(formatNumber(3, 'ordinalText'), isNull);
  });
}
