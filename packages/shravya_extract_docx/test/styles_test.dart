import 'package:shravya_extract_docx/src/styles.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

String stylesXml(String body) => '<w:styles xmlns:w="$wNs">$body</w:styles>';

void main() {
  final sheet = StyleSheet.parse(stylesXml(defaultStyles));

  test('docDefaults and the default paragraph style', () {
    final normal = sheet.style(null);
    expect(normal.fontSizePt, 11);
    expect(normal.spaceAfter, 160);
    expect(normal.lineTwips, 259);
    expect(normal.headingLevel, isNull);
    expect(sheet.style('NoSuchStyle').fontSizePt, 11);
  });

  test('a 3-level basedOn chain resolves, nearest value wins', () {
    final h3 = sheet.style('Heading3');
    expect(h3.fontSizePt, 12); // own
    expect(h3.bold, isTrue); // from Heading1
    expect(h3.keepNext, isTrue); // from Heading1
    expect(h3.spaceAfter, 0); // Heading1 overrides docDefaults
    expect(h3.headingLevel, 3);
    expect(sheet.style('Heading2').headingLevel, 2);
  });

  test('a translated heading ID is matched by its built-in name', () {
    expect(sheet.style('berschrift1').headingLevel, 1);
  });

  test('Title is level 0, and a style based on Title is not a title', () {
    final s = StyleSheet.parse(
      stylesXml(
        '$defaultStyles<w:style w:type="paragraph" w:styleId="Sub">'
        '<w:name w:val="My subtitle"/><w:basedOn w:val="Title"/></w:style>',
      ),
    );
    expect(s.style('Title').headingLevel, 0);
    expect(s.style('Sub').headingLevel, isNull);
    expect(s.style('Sub').fontSizePt, 28);
  });

  test('an outline level set on the paragraph makes it a heading', () {
    final pPr = parsePPr(
      '<w:pPr xmlns:w="$wNs"><w:outlineLvl w:val="1"/></w:pPr>',
    );
    expect(sheet.forParagraph('Normal', pPr).headingLevel, 2);
    // Outline level 9 means body text.
    final body = parsePPr(
      '<w:pPr xmlns:w="$wNs"><w:pStyle w:val="Heading1"/><w:outlineLvl w:val="9"/></w:pPr>',
    );
    expect(sheet.forParagraph('Heading1', body).headingLevel, isNull);
  });

  test('direct paragraph properties override the style', () {
    final pPr = parsePPr(
      '<w:pPr xmlns:w="$wNs"><w:spacing w:before="480" w:line="360"/>'
      '<w:pageBreakBefore/><w:numPr><w:ilvl w:val="1"/><w:numId w:val="3"/></w:numPr>'
      '<w:rPr><w:sz w:val="28"/></w:rPr></w:pPr>',
    );
    final s = sheet.forParagraph(null, pPr);
    expect(s.spaceBefore, 480);
    expect(s.lineTwips, 360);
    expect(s.pageBreakBefore, isTrue);
    expect(s.numId, 3);
    expect(s.ilvl, 1);
    expect(s.fontSizePt, 14);
  });

  test('line height: auto multiples and exact', () {
    expect(const ParaStyle(fontSizePt: 12).lineHeightPt, closeTo(14.04, 0.01));
    expect(
      const ParaStyle(fontSizePt: 12, lineTwips: 480).lineHeightPt,
      closeTo(28.08, 0.01),
    );
    expect(const ParaStyle(lineTwips: 300, lineRule: 'exact').lineHeightPt, 15);
  });

  test('a missing styles part gives Word defaults', () {
    expect(StyleSheet.parse(null).style('Heading1').fontSizePt, 11);
  });
}
