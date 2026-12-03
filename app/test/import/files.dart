// Test files: real corpus files, and small files made in a temp folder.
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const corpus = '../corpus';
final corpusPdf = '$corpus/pdf/acl-2020-main-703-bart.pdf';
final corpusDocx = '$corpus/docx/ASOEM_Issue_2.docx';
final corpusTxt = '$corpus/txt/crlf-pg2701.txt';
final scannedPdf =
    '$corpus/pdf/ntrs-19810009433-tech-briefs-index-1979-scanned.pdf';
const lockedDocx =
    '../packages/shravya_extract_docx/test/fixtures/password-protected.docx';

/// A temp folder, deleted after the test.
Directory tempDir() {
  final d = Directory.systemTemp.createTempSync('shravya_import_test');
  addTearDown(() {
    if (d.existsSync()) d.deleteSync(recursive: true);
  });
  return d;
}

/// Copies [from] into [dir] as [name] (for wrong-name cases).
String copyAs(Directory dir, String from, String name) =>
    File(from).copySync(p.join(dir.path, name)).path;

/// Writes [bytes] to [name] in [dir].
String write(Directory dir, String name, List<int> bytes) {
  final f = File(p.join(dir.path, name))..writeAsBytesSync(bytes);
  return f.path;
}

/// A file of exactly [size] bytes that starts with [head] (sparse where the
/// system allows, so 50 MB is quick to make).
String sized(Directory dir, String name, int size, List<int> head) {
  final f = File(p.join(dir.path, name));
  final raf = f.openSync(mode: FileMode.write);
  raf.writeFromSync(head);
  raf.setPositionSync(size - 1);
  raf.writeByteSync(0x20);
  raf.closeSync();
  return f.path;
}

const pngHead = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13];
const jpegHead = [0xFF, 0xD8, 0xFF, 0xE0, 0, 16, 0x4A, 0x46, 0x49, 0x46];
const oleHead = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0, 0, 0, 0];
final pdfHead = '%PDF-1.7\n'.codeUnits;
final textHead = 'Hello, this is plain text.\n'.codeUnits;

/// A ZIP that holds a spreadsheet-like part, not a Word file.
List<int> otherZip() {
  final a = Archive()
    ..addFile(ArchiveFile.string('xl/workbook.xml', '<workbook/>'))
    ..addFile(ArchiveFile.string('[Content_Types].xml', '<Types/>'));
  return ZipEncoder().encode(a);
}

/// One page locked with the password "secret" (made by
/// `fixtures/make_locked_pdf.py`).
const lockedPdf = 'test/import/fixtures/locked.pdf';
