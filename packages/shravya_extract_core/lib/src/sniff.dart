// What a file really is, from its first bytes (ST-07 spec 4.6, plan 4.6),
// so the right extractor is used whatever the file is called (spec Q3).
import 'dart:io';
import 'dart:typed_data';

import 'package:shravya_contracts/shravya_contracts.dart';

/// What [sniffFormat] found.
enum SniffedFormat {
  /// `%PDF-` in the first 1,024 bytes.
  pdf,

  /// A ZIP with a `word/` part: a Word file (.docx).
  docx,

  /// Another ZIP (a spreadsheet, an e-book, an archive).
  zipOther,

  /// An OLE compound file: an old Word file (.doc), or a password-protected
  /// .docx. The DOCX extractor tells them apart.
  ole,

  /// A PNG, JPEG, GIF, WebP or HEIC picture.
  image,

  /// Anything else, including an empty file. The TXT extractor decides
  /// whether it really is text.
  text,
}

/// The format to extract a [SniffedFormat] with, or null when the app
/// does not read that kind of file (another ZIP, a picture).
SourceFormat? formatFor(SniffedFormat s) => switch (s) {
  SniffedFormat.pdf => SourceFormat.pdf,
  SniffedFormat.docx || SniffedFormat.ole => SourceFormat.docx,
  SniffedFormat.text => SourceFormat.txt,
  SniffedFormat.zipOther || SniffedFormat.image => null,
};

/// Reads the start of [path] (and, for a ZIP, the list of names at its end)
/// and says what the file is. Throws [FileSystemException] if it can't be
/// read.
SniffedFormat sniffFormat(String path) {
  final raf = File(path).openSync();
  try {
    final size = raf.lengthSync();
    final head = raf.readSync(size < 1024 ? size : 1024);
    if (_isPdf(head)) return SniffedFormat.pdf;
    if (_starts(head, const [0x50, 0x4B, 0x03, 0x04]) ||
        _starts(head, const [0x50, 0x4B, 0x05, 0x06])) {
      return _hasWordPart(raf, size, head)
          ? SniffedFormat.docx
          : SniffedFormat.zipOther;
    }
    if (_starts(head, const [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])) {
      return SniffedFormat.ole;
    }
    if (_isImage(head)) return SniffedFormat.image;
    return SniffedFormat.text;
  } finally {
    raf.closeSync();
  }
}

bool _starts(List<int> b, List<int> magic, [int at = 0]) {
  if (b.length < at + magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (b[at + i] != magic[i]) return false;
  }
  return true;
}

/// `%PDF-` anywhere in the first 1,024 bytes (readers allow junk before it).
bool _isPdf(List<int> head) {
  const m = [0x25, 0x50, 0x44, 0x46, 0x2D];
  for (var i = 0; i + m.length <= head.length; i++) {
    if (_starts(head, m, i)) return true;
  }
  return false;
}

bool _isImage(List<int> h) =>
    _starts(h, const [0x89, 0x50, 0x4E, 0x47]) || // PNG
    _starts(h, const [0xFF, 0xD8, 0xFF]) || // JPEG
    _starts(h, 'GIF8'.codeUnits) ||
    (_starts(h, 'RIFF'.codeUnits) && _starts(h, 'WEBP'.codeUnits, 8)) ||
    (_starts(h, 'ftyp'.codeUnits, 4) &&
        const [
          'heic',
          'heix',
          'hevc',
          'mif1',
          'msf1',
          'avif',
        ].any((b) => _starts(h, b.codeUnits, 8)));

/// True when the ZIP's central directory names a `word/` part. When the
/// directory can't be found (a cut-off file), the start of the file is
/// searched instead, so a damaged Word file still goes to the DOCX
/// extractor (which then reports it as damaged).
bool _hasWordPart(RandomAccessFile raf, int size, List<int> head) {
  final names = _centralNames(raf, size);
  if (names != null) return names.any((n) => n.startsWith('word/'));
  return String.fromCharCodes(head).contains('word/') ||
      String.fromCharCodes(head).contains('[Content_Types].xml');
}

/// The names in the ZIP's central directory, or null if it can't be read.
List<String>? _centralNames(RandomAccessFile raf, int size) {
  // The end record is in the last 22 + 65,535 bytes.
  final tail = size < 65557 ? size : 65557;
  raf.setPositionSync(size - tail);
  final t = raf.readSync(tail);
  int? end;
  for (var i = t.length - 22; i >= 0; i--) {
    if (_starts(t, const [0x50, 0x4B, 0x05, 0x06], i)) {
      end = i;
      break;
    }
  }
  if (end == null) return null;
  final e = ByteData.sublistView(Uint8List.fromList(t), end);
  final count = e.getUint16(10, Endian.little);
  final dirSize = e.getUint32(12, Endian.little);
  final dirOffset = e.getUint32(16, Endian.little);
  if (dirOffset + dirSize > size || dirSize > 16 * 1024 * 1024) return null;
  raf.setPositionSync(dirOffset);
  final d = Uint8List.fromList(raf.readSync(dirSize));
  final bd = ByteData.sublistView(d);
  final names = <String>[];
  var at = 0;
  for (var k = 0; k < count && at + 46 <= d.length; k++) {
    if (bd.getUint32(at, Endian.little) != 0x02014B50) return null;
    final nameLen = bd.getUint16(at + 28, Endian.little);
    final extraLen = bd.getUint16(at + 30, Endian.little);
    final commentLen = bd.getUint16(at + 32, Endian.little);
    if (at + 46 + nameLen > d.length) return null;
    names.add(String.fromCharCodes(d, at + 46, at + 46 + nameLen));
    at += 46 + nameLen + extraLen + commentLen;
  }
  return names;
}
