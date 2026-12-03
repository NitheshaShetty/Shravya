import 'dart:io';

import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

/// ST-07 E1: the broken-file generator itself.
void main() {
  List<int> repo(String path) => File('../../$path').readAsBytesSync();
  final docx = repo('corpus/docx/ASOEM_Issue_2.docx');
  final txt = repo('corpus/txt/pg46.txt');

  test('the common copies: kinds and sizes', () {
    final c = brokenCopies(txt, other: docx);
    expect(
      [for (final f in c) f.kind],
      [
        BrokenKind.zeroBytes,
        BrokenKind.randomBytes,
        BrokenKind.cut10,
        BrokenKind.cut50,
        BrokenKind.cut90,
        BrokenKind.changedMiddle,
        BrokenKind.wrongType,
      ],
    );
    final n = txt.length;
    expect(
      [for (final f in c) f.bytes.length],
      [
        0,
        4096,
        (n * 0.1).floor(),
        (n * 0.5).floor(),
        (n * 0.9).floor(),
        n,
        docx.length,
      ],
    );
    final changed = c[5].bytes;
    var diff = 0;
    for (var i = 0; i < n; i++) {
      if (changed[i] != txt[i]) diff++;
    }
    expect(diff, 64);
  });

  test('the same seed gives the same files; another seed does not', () {
    final a = brokenCopies(txt, seed: 3);
    final b = brokenCopies(txt, seed: 3);
    final c = brokenCopies(txt, seed: 4);
    expect(a[1].bytes, b[1].bytes);
    expect(a[5].bytes, b[5].bytes);
    expect(a[1].bytes, isNot(c[1].bytes));
  });

  test('a ZIP read and written again keeps every part', () {
    final entries = readZip(docx);
    final again = readZip(writeZip(entries));
    expect([for (final e in again) e.name], [for (final e in entries) e.name]);
    for (var i = 0; i < entries.length; i++) {
      expect(again[i].data, entries[i].data, reason: entries[i].name);
    }
    // ZIP tools accept the CRCs: a stored ZIP of "hello" has the known one.
    final z = writeZip([ZipEntry('a.txt', 'hello'.codeUnits)]);
    expect(z.sublist(14, 18), [0x86, 0xA6, 0x10, 0x36]); // 0x3610A686
  });

  test('the Word-only copies', () {
    final c = brokenDocxCopies(docx);
    expect(
      [for (final f in c) f.kind],
      [
        BrokenKind.zipNotWord,
        BrokenKind.noMainPart,
        BrokenKind.brokenXml,
        BrokenKind.deepNesting,
      ],
    );
    List<String> names(BrokenFile f) => [
      for (final e in readZip(f.bytes)) e.name,
    ];
    expect(names(c[0]), isNot(contains('word/document.xml')));
    expect(names(c[0]).any((n) => n.startsWith('word/')), isFalse);
    expect(names(c[1]), isNot(contains('word/document.xml')));
    expect(names(c[1]), contains('[Content_Types].xml'));
    String main(BrokenFile f) => String.fromCharCodes(
      readZip(f.bytes).firstWhere((e) => e.name == 'word/document.xml').data,
    );
    expect(main(c[2]), isNot(endsWith('</w:document>')));
    expect('<w:tbl>'.allMatches(main(c[3])).length, deepNestingLevels);
  });

  test('fuzz copies: replayable, and all three kinds', () {
    final all = fuzzCopies(txt, seed: 11, count: 30).toList();
    expect(all, hasLength(30));
    expect(fuzzCopy(txt, seed: 11, copy: 17), all[17]);
    // Bytes changed keep the length; cut-outs and cut-offs shorten it.
    expect(all.where((c) => c.length == txt.length), isNotEmpty);
    expect(all.where((c) => c.length < txt.length), isNotEmpty);
    // Every third copy (one source file, when 3 are shared out) still gets
    // both: the kind does not follow the copy number.
    final third = [for (var k = 0; k < 30; k += 3) all[k]];
    expect(third.where((c) => c.length == txt.length), isNotEmpty);
    expect(third.where((c) => c.length < txt.length), isNotEmpty);
    expect(fuzzCopy(txt, seed: 12, copy: 0), isNot(all[0]));
  });
}
