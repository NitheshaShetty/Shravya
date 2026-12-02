// Writes one DOCX that uses every feature of the test builder, so CI can
// check that LibreOffice opens it (ST-03 task B2), and so CI can save it
// again with a password for the encrypted fixture (task B4).
//
// Run from packages/shravya_extract_docx:
//   dart run tool/make_builder_sample.dart OUTDIR
//
// Each feature carries a marker word (BUILDER-...), so the text LibreOffice
// reads back can be checked with grep.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../test/support/docx_builder.dart';

/// Each builder feature on its own, by name. The full sample is all of them
/// in this order.
final features = <String, String>{
  'headings': [
    p('BUILDER-TITLE sample', style: 'Title'),
    p('BUILDER-H1 heading one', style: 'Heading1'),
    p('BUILDER-H2 heading two', style: 'Heading2'),
    p('BUILDER-H3 heading three', style: 'Heading3'),
  ].join(),
  'runs': para(
    run('BUILDER-BOLD bold run', bold: true) +
        run(' BUILDER-HIDDEN hidden run', hidden: true),
  ),
  'lists': [
    p('BUILDER-LIST1 first numbered item', numId: 1),
    p('BUILDER-LIST2 nested numbered item', numId: 1, ilvl: 1),
    p('BUILDER-BULLET bulleted item', numId: 2),
  ].join(),
  'table': table([
    row([
      cell('BUILDER-SPAN spans two columns', span: 2),
      cell('BUILDER-MERGED merged down', vMerge: 'restart'),
    ]),
    row([
      cell('BUILDER-CELL-A'),
      cell(
        table(
          [
            row(['BUILDER-NESTED nested cell', 'BUILDER-NESTED2']),
          ],
          columns: 2,
          colTwips: 1000,
        ),
      ),
      cell('', vMerge: 'continue'),
    ]),
  ]),
  'tracked': para(
    run('BUILDER-INSERTED-BEFORE ') +
        inserted(run('BUILDER-INSERTED inserted text')) +
        deleted(' BUILDER-DELETED deleted text'),
  ),
  'field': para(run('Field: ') + field('DATE', 'BUILDER-FIELD field result')),
  'link': para(
    run('BUILDER-LINK ') + hyperlink(run('BUILDER-LINKTEXT link text')),
  ),
  'textbox': para(
    run('BUILDER-ANCHOR anchor paragraph') +
        textBox([p('BUILDER-TEXTBOX text box content')]),
  ),
  'notes': para(
    run('BUILDER-FOOTNOTE-REF footnote, endnote and comment references') +
        footnoteRef +
        endnoteRef +
        commentRef,
  ),
  'image': para(run('BUILDER-IMAGE image follows') + image),
  'breaks': [
    para(pageBreak + run('BUILDER-PAGE2 after a page break')),
    para(renderedBreak + run('BUILDER-RENDERED after a rendered break')),
    sectionEnd(),
    p('BUILDER-SECTION2 after a section break'),
  ].join(),
};

List<int> _build(String body) {
  final bytes = buildDocx(
    body,
    title: 'BUILDER-TITLE sample',
    appWords: 100,
    appPages: 3,
  );
  // The other half of the B2 check: archive and xml read it back.
  final zip = ZipDecoder().decodeBytes(bytes);
  for (final f in zip.files.where((f) => f.name.endsWith('.xml'))) {
    XmlDocument.parse(utf8.decode(f.content));
  }
  return bytes;
}

/// Writes OUTDIR/builder-sample.docx (every feature), plus
/// OUTDIR/probe-NAME.docx for each feature alone and probe-plain.docx (one
/// plain paragraph), so a file LibreOffice can't open can be narrowed down.
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/make_builder_sample.dart OUTDIR');
    exit(64);
  }
  final dir = Directory(args.single)..createSync(recursive: true);
  void write(String name, String body) {
    final bytes = _build(body);
    File('${dir.path}/$name.docx').writeAsBytesSync(bytes);
    stdout.writeln('$name.docx: ${bytes.length} bytes, all XML parts parse.');
  }

  write('builder-sample', features.values.join());
  write('probe-plain', p('BUILDER-PLAIN one plain paragraph'));
  features.forEach((name, body) => write('probe-$name', body));
}
