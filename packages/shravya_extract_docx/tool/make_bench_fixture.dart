// Writes the 120-page DOCX that the bench app times (ST-03 task G1).
//
// Run from packages/shravya_extract_docx:
//   dart run tool/make_bench_fixture.dart
//
// About 60,000 words over 120 Word pages. Each page after the first starts
// with Word's rendered break, so the extractor uses Word's layout, as it does
// for most Word-saved files. A chapter heading every 10 pages, a short
// numbered list and a small table every 5 pages, and plain paragraphs.
// The text is the same on every run (only the ZIP dates change).
import 'dart:io';

import '../test/support/docx_builder.dart';

const _out = '../../tools/extract_bench/assets/bench/fixture-120-pages.docx';

final _words =
    ('the reader listens while each page of text is turned into clear speech '
            'and a short pause marks every heading so that long documents stay '
            'easy to follow on any phone without looking at the screen')
        .split(' ');

String _sentence(int seed, int length) {
  final b = StringBuffer();
  for (var i = 0; i < length; i++) {
    final w = _words[(seed * 7 + i * 13) % _words.length];
    b.write(i == 0 ? '${w[0].toUpperCase()}${w.substring(1)}' : ' $w');
  }
  return '$b.';
}

/// About [words] words of plain prose.
String _paragraph(int seed, int words) {
  final parts = <String>[];
  var n = 0;
  var s = seed;
  while (n < words) {
    final len = 8 + s % 12;
    parts.add(_sentence(s++, len));
    n += len;
  }
  return parts.join(' ');
}

void main() {
  final b = StringBuffer();
  for (var page = 1; page <= 120; page++) {
    final pageStart = page > 1 ? renderedBreak : '';
    var words = 0;
    if (page % 10 == 1) {
      final chapter = page ~/ 10 + 1;
      b.write(para(pageStart + run('Chapter $chapter'), style: 'Heading1'));
      words += 2;
    } else {
      b.write(para(pageStart + run('Page $page.')));
      words += 2;
    }
    if (page % 5 == 0) {
      for (var i = 1; i <= 3; i++) {
        b.write(p(_sentence(page + i, 10), numId: 1));
      }
      b.write(
        table([
          for (var r = 0; r < 3; r++)
            row([for (var c = 0; c < 3; c++) cell(p('Row $r column $c'))]),
        ]),
      );
      words += 30 + 36;
    }
    var seed = page * 31;
    while (words < 500) {
      final n = 60 + seed % 40;
      b.write(p(_paragraph(seed++, n)));
      words += n;
    }
  }
  final bytes = buildDocx(
    b.toString(),
    title: 'Shravya bench fixture, 120 pages',
    appPages: 120,
    appWords: 60000,
  );
  File(_out).writeAsBytesSync(bytes);
  stdout.writeln('Wrote $_out (${bytes.length} bytes).');
}
