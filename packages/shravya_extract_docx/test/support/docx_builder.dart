/// Writes small, valid DOCX files for tests (ST-03 task B2).
///
/// Body content is built from the XML helpers below and passed to
/// [buildDocx]. Only what the tests need is modelled; everything else uses
/// Word's defaults.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

const wNs = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _ns =
    'xmlns:w="$wNs" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
    'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" '
    'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape" '
    'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:v="urn:schemas-microsoft-com:vml" '
    'xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math" '
    'mc:Ignorable="wps"';

String esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

// ---------------------------------------------------------------- runs

/// A text run. [hidden] sets `w:vanish`.
String run(
  String text, {
  bool bold = false,
  bool hidden = false,
  int? sizeHalfPt,
  String? lang,
}) {
  final rPr = [
    if (bold) '<w:b/>',
    if (hidden) '<w:vanish/>',
    if (sizeHalfPt != null) '<w:sz w:val="$sizeHalfPt"/>',
    if (lang != null) '<w:lang w:val="$lang"/>',
  ].join();
  return '<w:r>${rPr.isEmpty ? '' : '<w:rPr>$rPr</w:rPr>'}'
      '<w:t xml:space="preserve">${esc(text)}</w:t></w:r>';
}

const tab = '<w:r><w:tab/></w:r>';
const lineBreak = '<w:r><w:br/></w:r>';
const pageBreak = '<w:r><w:br w:type="page"/></w:r>';
const renderedBreak = '<w:r><w:lastRenderedPageBreak/></w:r>';
const noBreakHyphen = '<w:r><w:noBreakHyphen/></w:r>';
const footnoteRef = '<w:r><w:footnoteReference w:id="1"/></w:r>';
const endnoteRef = '<w:r><w:endnoteReference w:id="1"/></w:r>';
const commentRef = '<w:r><w:commentReference w:id="0"/></w:r>';
const equation = '<m:oMath><m:r><m:t>x=1</m:t></m:r></m:oMath>';
const image =
    '<w:r><w:drawing><wp:inline><a:graphic><a:graphicData/></a:graphic></wp:inline></w:drawing></w:r>';

String inserted(String runs) => '<w:ins w:id="1" w:author="t">$runs</w:ins>';
String deleted(String text) =>
    '<w:del w:id="2" w:author="t"><w:r><w:delText>${esc(text)}</w:delText></w:r></w:del>';
String hyperlink(String runs) => '<w:hyperlink r:id="rId9">$runs</w:hyperlink>';
String contentControl(String runs) =>
    '<w:sdt><w:sdtContent>$runs</w:sdtContent></w:sdt>';

/// A complex field showing [result] (code dropped by the extractor).
String field(String code, String result) =>
    '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
    '<w:r><w:instrText xml:space="preserve"> ${esc(code)} </w:instrText></w:r>'
    '<w:r><w:fldChar w:fldCharType="separate"/></w:r>'
    '${run(result)}'
    '<w:r><w:fldChar w:fldCharType="end"/></w:r>';

String simpleField(String code, String result) =>
    '<w:fldSimple w:instr="${esc(code)}">${run(result)}</w:fldSimple>';

/// A text box anchored in a paragraph, written the way Word does: the
/// modern shape in `mc:Choice` and a VML copy in `mc:Fallback`.
String textBox(List<String> paragraphs) {
  final content = '<w:txbxContent>${paragraphs.join()}</w:txbxContent>';
  return '<w:r><mc:AlternateContent>'
      '<mc:Choice Requires="wps"><w:drawing><wp:anchor><a:graphic><a:graphicData>'
      '<wps:wsp><wps:txbx>$content</wps:txbx></wps:wsp>'
      '</a:graphicData></a:graphic></wp:anchor></w:drawing></mc:Choice>'
      '<mc:Fallback><w:pict><v:shape><v:textbox>$content</v:textbox></v:shape></w:pict></mc:Fallback>'
      '</mc:AlternateContent></w:r>';
}

// ---------------------------------------------------------------- paragraphs

/// A paragraph. [content] is raw run XML; use [p] for plain text.
String para(
  String content, {
  String? style,
  int? numId,
  int ilvl = 0,
  bool pageBreakBefore = false,
  int? outlineLvl,
  String? sectPr,
  int? spacingBefore,
  int? spacingAfter,
}) {
  final pPr = [
    if (style != null) '<w:pStyle w:val="$style"/>',
    if (pageBreakBefore) '<w:pageBreakBefore/>',
    if (numId != null)
      '<w:numPr><w:ilvl w:val="$ilvl"/><w:numId w:val="$numId"/></w:numPr>',
    if (spacingBefore != null || spacingAfter != null)
      '<w:spacing${spacingBefore == null ? '' : ' w:before="$spacingBefore"'}'
          '${spacingAfter == null ? '' : ' w:after="$spacingAfter"'}/>',
    if (outlineLvl != null) '<w:outlineLvl w:val="$outlineLvl"/>',
    ?sectPr,
  ].join();
  return '<w:p>${pPr.isEmpty ? '' : '<w:pPr>$pPr</w:pPr>'}$content</w:p>';
}

/// A paragraph of plain text.
String p(
  String text, {
  String? style,
  int? numId,
  int ilvl = 0,
  bool pageBreakBefore = false,
}) => para(
  run(text),
  style: style,
  numId: numId,
  ilvl: ilvl,
  pageBreakBefore: pageBreakBefore,
);

// ---------------------------------------------------------------- tables

/// A table cell. [span] sets gridSpan; [vMerge] is 'restart' or 'continue'.
String cell(
  String content, {
  int span = 1,
  String? vMerge,
  int widthTwips = 2000,
}) {
  final tcPr = [
    '<w:tcW w:w="$widthTwips" w:type="dxa"/>',
    if (span > 1) '<w:gridSpan w:val="$span"/>',
    if (vMerge == 'restart') '<w:vMerge w:val="restart"/>',
    if (vMerge == 'continue') '<w:vMerge/>',
  ].join();
  final body = content.startsWith('<') ? content : p(content);
  return '<w:tc><w:tcPr>$tcPr</w:tcPr>$body</w:tc>';
}

String row(List<String> cells) =>
    '<w:tr>${[for (final c in cells) c.startsWith('<w:tc>') ? c : cell(c)].join()}</w:tr>';

String table(List<String> rows, {int columns = 3, int colTwips = 2000}) =>
    '<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr>'
    '<w:tblGrid>${'<w:gridCol w:w="$colTwips"/>' * columns}</w:tblGrid>'
    '${rows.map((r) => r.startsWith('<w:tr>') ? r : r).join()}</w:tbl>';

// ---------------------------------------------------------------- sections

/// Section properties. Sizes in twips (1/1440 inch). Default: A4 portrait,
/// 1-inch margins.
String sectPr({
  String type = 'nextPage',
  int width = 11906,
  int height = 16838,
  int margin = 1440,
  int columns = 1,
  bool landscape = false,
}) =>
    '<w:sectPr><w:type w:val="$type"/>'
    '<w:pgSz w:w="$width" w:h="$height"${landscape ? ' w:orient="landscape"' : ''}/>'
    '<w:pgMar w:top="$margin" w:right="$margin" w:bottom="$margin" w:left="$margin" '
    'w:header="708" w:footer="708" w:gutter="0"/>'
    '${columns > 1 ? '<w:cols w:num="$columns" w:space="708"/>' : ''}</w:sectPr>';

/// A paragraph that ends a section (its sectPr applies to the section before).
String sectionEnd({String type = 'nextPage', bool landscape = false}) => para(
  '',
  sectPr: landscape
      ? sectPr(type: type, width: 16838, height: 11906, landscape: true)
      : sectPr(type: type),
);

// ---------------------------------------------------------------- parts

const defaultStyles =
    '<w:docDefaults><w:rPrDefault><w:rPr><w:sz w:val="22"/><w:lang w:val="en-GB"/></w:rPr></w:rPrDefault>'
    '<w:pPrDefault><w:pPr><w:spacing w:after="160" w:line="259" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
    '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/>'
    '<w:rPr><w:sz w:val="56"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/>'
    '<w:pPr><w:keepNext/><w:spacing w:before="240" w:after="0"/><w:outlineLvl w:val="0"/></w:pPr><w:rPr><w:b/><w:sz w:val="32"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Heading1"/>'
    '<w:pPr><w:outlineLvl w:val="1"/></w:pPr><w:rPr><w:sz w:val="26"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:basedOn w:val="Heading2"/>'
    '<w:pPr><w:outlineLvl w:val="2"/></w:pPr><w:rPr><w:sz w:val="24"/></w:rPr></w:style>'
    // A German Word heading: translated ID, English built-in name.
    '<w:style w:type="paragraph" w:styleId="berschrift1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/>'
    '<w:rPr><w:b/><w:sz w:val="32"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/>'
    '<w:pPr><w:ind w:left="720"/></w:pPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Quote"><w:name w:val="Quote"/><w:basedOn w:val="Normal"/></w:style>';

/// Lists: numId 1 decimal "1." with level 2 "%1.%2.", numId 2 bullets,
/// numId 3 lowerLetter "a)", numId 4 lowerRoman "i.", numId 5 a second
/// decimal list (its own count).
const defaultNumbering =
    '<w:abstractNum w:abstractNumId="0">'
    '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl>'
    '<w:lvl w:ilvl="1"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1.%2."/></w:lvl>'
    '</w:abstractNum>'
    '<w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/></w:lvl></w:abstractNum>'
    '<w:abstractNum w:abstractNumId="2"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="lowerLetter"/><w:lvlText w:val="%1)"/></w:lvl></w:abstractNum>'
    '<w:abstractNum w:abstractNumId="3"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="lowerRoman"/><w:lvlText w:val="%1."/></w:lvl></w:abstractNum>'
    '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
    '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
    '<w:num w:numId="3"><w:abstractNumId w:val="2"/></w:num>'
    '<w:num w:numId="4"><w:abstractNumId w:val="3"/></w:num>'
    '<w:num w:numId="5"><w:abstractNumId w:val="0"/><w:lvlOverride w:ilvl="0"><w:startOverride w:val="1"/></w:lvlOverride></w:num>';

/// A complete `word/document.xml` for [body], for tests of the body reader.
String doc(String body, {String? finalSectPr}) =>
    '<?xml version="1.0" encoding="UTF-8"?><w:document $_ns><w:body>'
    '$body${finalSectPr ?? sectPr()}</w:body></w:document>';

/// The bytes of a DOCX whose body is [body] (paragraphs and tables, in
/// order), ending with [finalSectPr].
List<int> buildDocx(
  String body, {
  String? finalSectPr,
  String styles = defaultStyles,
  String numbering = defaultNumbering,
  String? title,
  int? appWords,
  int? appPages,
  String application = 'Microsoft Office Word',
  bool strict = false,
  Map<String, List<int>> extraParts = const {},
}) {
  final docNs = strict
      ? 'xmlns:w="http://purl.oclc.org/ooxml/wordprocessingml/main"'
      : _ns;
  final document =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document $docNs><w:body>$body${finalSectPr ?? sectPr()}</w:body></w:document>';
  // A reference to a footnote, endnote or comment needs its part, or
  // LibreOffice refuses the file (found by the B2 check). The extractor never
  // reads these parts.
  final notes = [
    for (final n in _noteParts)
      if (body.contains('<w:${n.reference} ')) n,
  ];
  final contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Default Extension="png" ContentType="image/png"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
      '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>'
      '${[for (final n in notes) '<Override PartName="/word/${n.part}" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.${n.contentType}+xml"/>'].join()}'
      '</Types>';
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>'
      '</Relationships>';
  final docRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>'
      '<Relationship Id="rId9" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink" Target="https://example.org" TargetMode="External"/>'
      '${[for (final n in notes) '<Relationship Id="${n.relId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/${n.relType}" Target="${n.part}"/>'].join()}'
      '</Relationships>';
  final core =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/">'
      '${title == null ? '' : '<dc:title>${esc(title)}</dc:title>'}</cp:coreProperties>';
  final app =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">'
      '<Application>${esc(application)}</Application>'
      '${appWords == null ? '' : '<Words>$appWords</Words>'}'
      '${appPages == null ? '' : '<Pages>$appPages</Pages>'}</Properties>';
  final archive = Archive();
  void add(String name, String text) =>
      archive.add(ArchiveFile.string(name, text));
  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rels);
  add('word/_rels/document.xml.rels', docRels);
  add('word/document.xml', document);
  add(
    'word/styles.xml',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles $_ns>$styles</w:styles>',
  );
  add(
    'word/numbering.xml',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:numbering $_ns>$numbering</w:numbering>',
  );
  add('docProps/core.xml', core);
  add('docProps/app.xml', app);
  for (final n in notes) {
    add(
      'word/${n.part}',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>${n.xml}',
    );
  }
  extraParts.forEach(
    (name, bytes) => archive.add(ArchiveFile.bytes(name, bytes)),
  );
  return ZipEncoder().encodeBytes(archive);
}

/// The part that a footnote, endnote or comment reference (id 1, or 0 for
/// comments, as in the helpers above) points to.
typedef _NotePart = ({
  String reference,
  String part,
  String contentType,
  String relType,
  String relId,
  String xml,
});

const List<_NotePart> _noteParts = [
  (
    reference: 'footnoteReference',
    part: 'footnotes.xml',
    contentType: 'footnotes',
    relType: 'footnotes',
    relId: 'rId20',
    xml:
        '<w:footnotes $_ns><w:footnote w:id="1"><w:p><w:r>'
        '<w:t>A footnote.</w:t></w:r></w:p></w:footnote></w:footnotes>',
  ),
  (
    reference: 'endnoteReference',
    part: 'endnotes.xml',
    contentType: 'endnotes',
    relType: 'endnotes',
    relId: 'rId21',
    xml:
        '<w:endnotes $_ns><w:endnote w:id="1"><w:p><w:r>'
        '<w:t>An endnote.</w:t></w:r></w:p></w:endnote></w:endnotes>',
  ),
  (
    reference: 'commentReference',
    part: 'comments.xml',
    contentType: 'comments',
    relType: 'comments',
    relId: 'rId22',
    xml:
        '<w:comments $_ns><w:comment w:id="0" w:author="t"><w:p><w:r>'
        '<w:t>A comment.</w:t></w:r></w:p></w:comment></w:comments>',
  ),
];

/// Writes [bytes] to a new temp file named [name] and returns its path. The
/// directory is deleted when the test ends if [cleanup] registers it.
Future<String> writeTemp(List<int> bytes, {String name = 'doc.docx'}) async {
  final dir = await Directory.systemTemp.createTemp('shravya_docx_');
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes);
  return f.path;
}

/// UTF-8 bytes, for extra parts.
List<int> bytesOf(String s) => utf8.encode(s);
