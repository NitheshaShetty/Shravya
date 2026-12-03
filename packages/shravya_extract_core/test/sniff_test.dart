import 'dart:io';
import 'dart:typed_data';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

/// ST-07 C3: the real file type from the first bytes.
void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('sniff'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  String write(String name, List<int> bytes) {
    final f = File('${tmp.path}/$name')..writeAsBytesSync(bytes);
    return f.path;
  }

  List<int> repo(String path) => File('../../$path').readAsBytesSync();
  final pdf = repo('tools/extract_bench/assets/bench/fixture-120-pages.pdf');
  final docx = repo('corpus/docx/ASOEM_Issue_2.docx');
  final txt = repo('corpus/txt/pg46.txt');

  /// A stored (uncompressed) ZIP holding [names], built by hand.
  List<int> zip(List<String> names) {
    final out = BytesBuilder();
    final central = BytesBuilder();
    for (final n in names) {
      final offset = out.length;
      final name = n.codeUnits;
      out.add(
        (ByteData(30)
              ..setUint32(0, 0x04034B50, Endian.little)
              ..setUint16(26, name.length, Endian.little))
            .buffer
            .asUint8List(),
      );
      out.add(name);
      central.add(
        (ByteData(46)
              ..setUint32(0, 0x02014B50, Endian.little)
              ..setUint16(28, name.length, Endian.little)
              ..setUint32(42, offset, Endian.little))
            .buffer
            .asUint8List(),
      );
      central.add(name);
    }
    final dirOffset = out.length;
    final dir = central.takeBytes();
    out.add(dir);
    out.add(
      (ByteData(22)
            ..setUint32(0, 0x06054B50, Endian.little)
            ..setUint16(8, names.length, Endian.little)
            ..setUint16(10, names.length, Endian.little)
            ..setUint32(12, dir.length, Endian.little)
            ..setUint32(16, dirOffset, Endian.little))
          .buffer
          .asUint8List(),
    );
    return out.takeBytes();
  }

  SniffedFormat sniff(String name, List<int> bytes) =>
      sniffFormat(write(name, bytes));

  test('real files, whatever they are called', () {
    expect(sniff('a.pdf', pdf), SniffedFormat.pdf);
    expect(sniff('a.docx', pdf), SniffedFormat.pdf);
    expect(sniff('b.pdf', docx), SniffedFormat.docx);
    expect(sniff('b.txt', docx), SniffedFormat.docx);
    expect(sniff('c.docx', txt), SniffedFormat.text);
  });

  test('junk before %PDF- is still a PDF', () {
    expect(
      sniff('d.pdf', [...'garbage\r\n'.codeUnits, ...pdf]),
      SniffedFormat.pdf,
    );
  });

  test('an old .doc (OLE) header', () {
    expect(
      sniff('e.docx', [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0, 0]),
      SniffedFormat.ole,
    );
  });

  test('pictures', () {
    expect(
      sniff('f.pdf', [0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]),
      SniffedFormat.image,
    );
    expect(
      sniff('g.txt', [0xFF, 0xD8, 0xFF, 0xE0, 0, 16]),
      SniffedFormat.image,
    );
    expect(
      sniff('h.docx', [0, 0, 0, 24, ...'ftypheic'.codeUnits]),
      SniffedFormat.image,
    );
  });

  test('a ZIP of other files, and a Word ZIP built by hand', () {
    expect(
      sniff('i.docx', zip(['mimetype', 'content.xml'])),
      SniffedFormat.zipOther,
    );
    expect(
      sniff('j.zip', zip(['[Content_Types].xml', 'word/document.xml'])),
      SniffedFormat.docx,
    );
  });

  test('a cut-off Word file still goes to the DOCX reader', () {
    expect(sniff('k.docx', docx.sublist(0, 4096)), SniffedFormat.docx);
  });

  test('an empty file is text', () {
    expect(sniff('l.txt', []), SniffedFormat.text);
  });

  test('formats to extract with', () {
    expect(formatFor(SniffedFormat.pdf), SourceFormat.pdf);
    expect(formatFor(SniffedFormat.docx), SourceFormat.docx);
    expect(formatFor(SniffedFormat.ole), SourceFormat.docx);
    expect(formatFor(SniffedFormat.text), SourceFormat.txt);
    expect(formatFor(SniffedFormat.image), isNull);
    expect(formatFor(SniffedFormat.zipOther), isNull);
  });
}
