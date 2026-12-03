// Broken copies of real files, for tests (ST-07 spec 4.4 and 4.5, plan 4.7).
// Pure Dart; dart:io only for raw deflate when a Word part is rewritten.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// What was done to make a [BrokenFile].
enum BrokenKind {
  zeroBytes,
  randomBytes,
  cut10,
  cut50,
  cut90,
  changedMiddle,

  /// Another format's bytes under this format's name.
  wrongType,

  /// A ZIP of other files (an e-book, a spreadsheet).
  zipNotWord,

  /// A Word file without `word/document.xml`.
  noMainPart,

  /// A Word file whose `word/document.xml` is cut in the middle.
  brokenXml,

  /// A Word file whose body nests tables [deepNestingLevels] deep.
  deepNesting,
}

/// How deep [BrokenKind.deepNesting] nests tables.
const deepNestingLevels = 5000;

/// One broken copy.
class BrokenFile {
  const BrokenFile(this.kind, this.bytes);
  final BrokenKind kind;
  final Uint8List bytes;

  @override
  String toString() => '${kind.name} (${bytes.length} bytes)';
}

/// The broken copies every format gets, made from [source]. [seed] fixes
/// the random bytes. [other] is a file of another format, for
/// [BrokenKind.wrongType].
List<BrokenFile> brokenCopies(
  List<int> source, {
  int seed = 7,
  List<int>? other,
}) {
  final rnd = Random(seed);
  final n = source.length;
  Uint8List cut(double f) =>
      Uint8List.fromList(source.sublist(0, (n * f).floor()));
  final changed = Uint8List.fromList(source);
  // 64 bytes changed around the middle.
  for (var i = 0; i < 64 && n > 0; i++) {
    final at = (n ~/ 2 + i) % n;
    changed[at] = (changed[at] + 1 + rnd.nextInt(255)) & 0xFF;
  }
  return [
    BrokenFile(BrokenKind.zeroBytes, Uint8List(0)),
    BrokenFile(
      BrokenKind.randomBytes,
      Uint8List.fromList([for (var i = 0; i < 4096; i++) rnd.nextInt(256)]),
    ),
    BrokenFile(BrokenKind.cut10, cut(0.1)),
    BrokenFile(BrokenKind.cut50, cut(0.5)),
    BrokenFile(BrokenKind.cut90, cut(0.9)),
    BrokenFile(BrokenKind.changedMiddle, changed),
    if (other != null)
      BrokenFile(BrokenKind.wrongType, Uint8List.fromList(other)),
  ];
}

/// The Word-only broken copies, made from a real .docx.
List<BrokenFile> brokenDocxCopies(List<int> docx) {
  final entries = readZip(docx);
  const main = 'word/document.xml';
  final xml = entries.firstWhere((e) => e.name == main).data;
  final open = String.fromCharCodes(xml, 0, xml.length ~/ 2);
  final body = StringBuffer()
    ..write(
      String.fromCharCodes(
        xml,
        0,
        String.fromCharCodes(xml).indexOf('<w:body>') + 8,
      ),
    );
  for (var i = 0; i < deepNestingLevels; i++) {
    body.write('<w:tbl><w:tr><w:tc>');
  }
  body.write('<w:p><w:r><w:t>Deep</w:t></w:r></w:p>');
  for (var i = 0; i < deepNestingLevels; i++) {
    body.write('</w:tc></w:tr></w:tbl>');
  }
  body.write('</w:body></w:document>');
  List<ZipEntry> replaced(String name, List<int> data) => [
    for (final e in entries) e.name == name ? ZipEntry(name, data) : e,
  ];
  return [
    BrokenFile(
      BrokenKind.zipNotWord,
      writeZip([
        ZipEntry('mimetype', 'application/epub+zip'.codeUnits),
        ZipEntry('META-INF/container.xml', '<container/>'.codeUnits),
        ZipEntry(
          'OEBPS/chapter1.xhtml',
          '<html><body>Hi</body></html>'.codeUnits,
        ),
      ]),
    ),
    BrokenFile(
      BrokenKind.noMainPart,
      writeZip([
        for (final e in entries)
          if (e.name != main) e,
      ]),
    ),
    BrokenFile(BrokenKind.brokenXml, writeZip(replaced(main, open.codeUnits))),
    BrokenFile(
      BrokenKind.deepNesting,
      writeZip(replaced(main, body.toString().codeUnits)),
    ),
  ];
}

/// [count] damaged copies of [source] for the fuzz check (spec 4.5): random
/// byte changes, cut-outs and cut-offs. Copy `k` of `seed` is always the
/// same, so a failure can be replayed with [fuzzCopy].
Iterable<Uint8List> fuzzCopies(
  List<int> source, {
  required int seed,
  int count = 200,
}) sync* {
  for (var k = 0; k < count; k++) {
    yield fuzzCopy(source, seed: seed, copy: k);
  }
}

/// Copy [copy] of [fuzzCopies].
Uint8List fuzzCopy(List<int> source, {required int seed, required int copy}) {
  final rnd = Random(seed * 100003 + copy);
  final n = source.length;
  if (n == 0) return Uint8List(0);
  // Chosen at random, not from [copy], so that every source file gets
  // every kind when copies are shared out in turn.
  switch (rnd.nextInt(3)) {
    case 0: // 1 to 32 random bytes changed anywhere.
      final out = Uint8List.fromList(source);
      for (var i = rnd.nextInt(32); i >= 0; i--) {
        out[rnd.nextInt(n)] = rnd.nextInt(256);
      }
      return out;
    case 1: // A piece of up to 4 KB cut out.
      final at = rnd.nextInt(n);
      final len = min(1 + rnd.nextInt(4096), n - at);
      return Uint8List.fromList([
        ...source.sublist(0, at),
        ...source.sublist(at + len),
      ]);
    default: // Cut off somewhere.
      return Uint8List.fromList(source.sublist(0, rnd.nextInt(n)));
  }
}

/// One ZIP member, decompressed.
class ZipEntry {
  ZipEntry(this.name, List<int> data) : data = Uint8List.fromList(data);
  final String name;
  final Uint8List data;
}

/// Reads every member of a ZIP (stored or deflated) from its central
/// directory. For tests only: no limits.
List<ZipEntry> readZip(List<int> zip) {
  final b = ByteData.sublistView(Uint8List.fromList(zip));
  var end = zip.length - 22;
  while (end >= 0 && b.getUint32(end, Endian.little) != 0x06054B50) {
    end--;
  }
  if (end < 0) throw const FormatException('not a ZIP');
  final count = b.getUint16(end + 10, Endian.little);
  var at = b.getUint32(end + 16, Endian.little);
  final out = <ZipEntry>[];
  for (var k = 0; k < count; k++) {
    final method = b.getUint16(at + 10, Endian.little);
    final size = b.getUint32(at + 20, Endian.little);
    final nameLen = b.getUint16(at + 28, Endian.little);
    final extra = b.getUint16(at + 30, Endian.little);
    final comment = b.getUint16(at + 32, Endian.little);
    final local = b.getUint32(at + 42, Endian.little);
    final name = String.fromCharCodes(zip, at + 46, at + 46 + nameLen);
    final start =
        local +
        30 +
        b.getUint16(local + 26, Endian.little) +
        b.getUint16(local + 28, Endian.little);
    final raw = zip.sublist(start, start + size);
    out.add(
      ZipEntry(name, method == 0 ? raw : ZLibDecoder(raw: true).convert(raw)),
    );
    at += 46 + nameLen + extra + comment;
  }
  return out;
}

/// Writes [entries] as a stored (uncompressed) ZIP.
Uint8List writeZip(List<ZipEntry> entries) {
  final out = BytesBuilder();
  final dir = BytesBuilder();
  for (final e in entries) {
    final name = e.name.codeUnits;
    final crc = _crc32(e.data);
    final offset = out.length;
    final local = ByteData(30)
      ..setUint32(0, 0x04034B50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, e.data.length, Endian.little)
      ..setUint32(22, e.data.length, Endian.little)
      ..setUint16(26, name.length, Endian.little);
    out
      ..add(local.buffer.asUint8List())
      ..add(name)
      ..add(e.data);
    final central = ByteData(46)
      ..setUint32(0, 0x02014B50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, e.data.length, Endian.little)
      ..setUint32(24, e.data.length, Endian.little)
      ..setUint16(28, name.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    dir
      ..add(central.buffer.asUint8List())
      ..add(name);
  }
  final dirOffset = out.length;
  final d = dir.takeBytes();
  out.add(d);
  out.add(
    (ByteData(22)
          ..setUint32(0, 0x06054B50, Endian.little)
          ..setUint16(8, entries.length, Endian.little)
          ..setUint16(10, entries.length, Endian.little)
          ..setUint32(12, d.length, Endian.little)
          ..setUint32(16, dirOffset, Endian.little))
        .buffer
        .asUint8List(),
  );
  return out.takeBytes();
}

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}
