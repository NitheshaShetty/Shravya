import 'dart:io';

import 'package:pdf/widgets.dart' as pw;
import 'package:shravya_extract/shravya_extract.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late String path;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('shravya_reader_');
    path = '${tmp.path}/three-pages.pdf';
    final doc = pw.Document();
    for (var i = 1; i <= 3; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Text('Page $i of the spike.')));
    }
    await File(path).writeAsBytes(await doc.save());
  });

  tearDownAll(() => tmp.delete(recursive: true));

  test('opens a generated PDF and reads text from every page', () {
    final reader = PdfiumReader.open(path);
    addTearDown(reader.close);
    expect(reader.pageCount, 3);
    for (var i = 0; i < 3; i++) {
      expect(reader.text(i), contains('Page ${i + 1} of the spike.'));
    }
  });

  test('character boxes are inside the page and ordered left to right', () {
    final reader = PdfiumReader.open(path);
    addTearDown(reader.close);
    final chars = reader.chars(0).where((c) => c.code != 0x20).toList();
    expect(chars, isNotEmpty);
    for (final c in chars) {
      expect(c.right, greaterThan(c.left));
      expect(c.top, greaterThan(c.bottom));
    }
    for (var i = 1; i < chars.length; i++) {
      expect(chars[i].left, greaterThanOrEqualTo(chars[i - 1].left));
    }
  });

  test('a missing file fails with a PDFium error', () {
    expect(
      () => PdfiumReader.open('${tmp.path}/missing.pdf'),
      throwsA(isA<PdfOpenException>()),
    );
  });
}
