import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_docx/src/package_reader.dart';
import 'package:test/test.dart';

import 'support/docx_builder.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<ExtractionException>().having((e) => e.code, 'code', code));

DocxPackage openBytes(List<int> bytes, {int maxBytes = 50 << 20}) {
  final dir = Directory.systemTemp.createTempSync('shravya_pkg_');
  addTearDown(() => dir.deleteSync(recursive: true));
  final f = File('${dir.path}/x.docx')..writeAsBytesSync(bytes);
  final pkg = DocxPackage.open(f.path, maxBytes: maxBytes);
  addTearDown(pkg.close);
  return pkg;
}

/// An OLE compound file header followed by a directory name in UTF-16LE.
List<int> oleWith(String streamName) => [
  0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, //
  ...List.filled(504, 0),
  for (final c in streamName.codeUnits) ...[c, 0],
  ...List.filled(64, 0),
];

void main() {
  test('a main part larger than 64 KB reads in full', () {
    final body = List.generate(
      3000,
      (i) => p('Paragraph $i of filler.'),
    ).join();
    final pkg = openBytes(buildDocx(body));
    expect(pkg.readText(pkg.mainPart), contains('Paragraph 2999 of filler.'));
  });

  test('a valid DOCX opens and finds word/document.xml', () {
    final pkg = openBytes(buildDocx(p('Hello')));
    expect(pkg.mainPart, 'word/document.xml');
    expect(pkg.wordDir, 'word/');
    expect(pkg.readText(pkg.mainPart), contains('Hello'));
    // A part can be read more than once.
    expect(pkg.readText(pkg.mainPart), contains('Hello'));
    expect(pkg.readText('word/missing.xml'), isNull);
  });

  group('errors (spec 7)', () {
    test('random bytes are docx.corrupted', () {
      expect(
        () => openBytes(List.generate(4000, (i) => (i * 37) & 0xFF)),
        throwsCode(ExtractionErrors.docxCorrupted),
      );
    });

    test('a truncated ZIP is docx.corrupted', () {
      final bytes = buildDocx(p('Hello'));
      expect(
        () => openBytes(bytes.sublist(0, bytes.length ~/ 2)),
        throwsCode(ExtractionErrors.docxCorrupted),
      );
    });

    test('a ZIP without the main document is docx.corrupted', () {
      final a = Archive()..add(ArchiveFile.string('hello.txt', 'hi'));
      expect(
        () => openBytes(ZipEncoder().encodeBytes(a)),
        throwsCode(ExtractionErrors.docxCorrupted),
      );
    });

    test('a password-protected DOCX (OLE with EncryptedPackage) is '
        'docx.encrypted', () {
      expect(
        () => openBytes(oleWith('EncryptedPackage')),
        throwsCode(ExtractionErrors.docxEncrypted),
      );
    });

    test('an old .doc (OLE with WordDocument) is docx.unsupported', () {
      expect(
        () => openBytes(oleWith('WordDocument')),
        throwsCode(ExtractionErrors.docxUnsupported),
      );
    });

    test('Strict Open XML is docx.unsupported', () {
      expect(
        () => openBytes(buildDocx(p('Hello'), strict: true)),
        throwsCode(ExtractionErrors.docxUnsupported),
      );
    });

    test('over the byte limit is docx.tooLarge, before opening', () {
      expect(
        () => openBytes(buildDocx(p('Hello')), maxBytes: 100),
        throwsCode(ExtractionErrors.docxTooLarge),
      );
    });

    test('a zip bomb is docx.tooLarge while decompressing', () {
      final bomb = Archive()
        ..add(ArchiveFile.string('[Content_Types].xml', '<Types/>'))
        ..add(ArchiveFile.bytes('word/document.xml', Uint8List(40 << 20)));
      expect(
        () => openBytes(ZipEncoder().encodeBytes(bomb)),
        throwsCode(ExtractionErrors.docxTooLarge),
      );
    });
  });
}
