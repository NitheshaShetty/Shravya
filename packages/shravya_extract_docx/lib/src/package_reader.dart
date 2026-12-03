import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

/// Limits on how far the parts we read may expand (plan 4.1).
class ExpansionLimits {
  const ExpansionLimits({
    this.totalBytes = 256 * 1024 * 1024,
    this.maxRatio = 100,
  });

  /// Total decompressed size of all parts read.
  final int totalBytes;

  /// Largest allowed decompressed size / compressed size for one part.
  final int maxRatio;
}

const _mainTypes = {
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml',
  'application/vnd.ms-word.document.macroEnabled.main+xml',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml',
  'application/vnd.ms-word.template.macroEnabledTemplate.main+xml',
};

/// An open DOCX package: the ZIP, read straight from the file, one part at
/// a time. Media parts are never decompressed.
class DocxPackage {
  DocxPackage._(
    this._input,
    this._zip,
    this._compressed,
    this.mainPart,
    this._limits,
  );

  final InputFileStream _input;
  final Archive _zip;
  final Map<String, int> _compressed;
  final ExpansionLimits _limits;
  int _expanded = 0;
  Uint8List? _main;

  /// Path of the main document part inside the ZIP, normally
  /// `word/document.xml`.
  final String mainPart;

  /// Folder of the main part, for its related parts (`word/`).
  String get wordDir {
    final i = mainPart.lastIndexOf('/');
    return i < 0 ? '' : mainPart.substring(0, i + 1);
  }

  /// Opens [path]. Throws [ExtractionException] with a `docx.*` code when the
  /// file is too big, encrypted, an old `.doc`, Strict Open XML, or broken.
  static DocxPackage open(
    String path, {
    required int maxBytes,
    ExpansionLimits limits = const ExpansionLimits(),
  }) {
    final file = File(path);
    if (!file.existsSync()) {
      throw ExtractionException(
        ExtractionErrors.docxCorrupted,
        'File not found: $path',
      );
    }
    final size = file.lengthSync();
    if (size > maxBytes) {
      throw ExtractionException(
        ExtractionErrors.docxTooLarge,
        'File is $size bytes; the limit is $maxBytes.',
      );
    }
    _sniff(file, size);

    final input = InputFileStream(path);
    final Archive zip;
    final decoder = ZipDecoder();
    try {
      zip = decoder.decodeStream(input, verify: true);
    } catch (e) {
      input.closeSync();
      throw ExtractionException(
        ExtractionErrors.docxCorrupted,
        'Not a readable ZIP: $e',
      );
    }
    // From here on, any failure must close the file (ST-07 E3: the fuzz
    // check found damaged files left open when the main part was missing).
    try {
      final compressed = {
        for (final h in decoder.directory.fileHeaders)
          h.filename: h.compressedSize,
      };
      final pkg = DocxPackage._(input, zip, compressed, '', limits);
      final main = pkg._findMainPart();
      final opened = DocxPackage._(input, zip, compressed, main, limits);
      // Read once, in full and within the limits. Stopping a part's
      // decompression part-way breaks later reads of it, so it is kept.
      opened._main = opened._decompress(main);
      if (_isStrict(opened._main!)) {
        throw const ExtractionException(
          ExtractionErrors.docxUnsupported,
          'Strict Open XML documents are not supported.',
        );
      }
      return opened;
    } catch (_) {
      input.closeSync();
      rethrow;
    }
  }

  /// Whether [name] exists in the package.
  bool has(String name) => _zip.findFile(name) != null;

  /// The text of part [name] (UTF-8), or null when it doesn't exist.
  /// Enforces the expansion limits while decompressing.
  String? readText(String name) {
    final bytes = readBytes(name);
    if (bytes == null) return null;
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException catch (e) {
      throw ExtractionException(
        ExtractionErrors.docxCorrupted,
        '$name is not valid UTF-8: $e',
      );
    }
  }

  /// The bytes of part [name], or null when it doesn't exist.
  Uint8List? readBytes(String name) {
    if (name == mainPart && _main != null) return _main;
    return _decompress(name);
  }

  Uint8List? _decompress(String name) {
    final f = _zip.findFile(name);
    if (f == null) return null;
    final compressed = _compressed[name] ?? f.size;
    final ratioCap = compressed <= 0
        ? _limits.totalBytes
        : compressed * _limits.maxRatio;
    final remaining = _limits.totalBytes - _expanded;
    final cap = ratioCap < remaining ? ratioCap : remaining;
    final out = _CappedOutput(cap < 1024 * 1024 ? 1024 * 1024 : cap);
    try {
      f.decompress(out);
    } catch (e) {
      // The inflater may wrap our cap exception, so check the flag.
      if (out.exceeded) {
        throw ExtractionException(
          ExtractionErrors.docxTooLarge,
          '$name expands past the limit (compressed $compressed bytes).',
        );
      }
      throw ExtractionException(
        ExtractionErrors.docxCorrupted,
        'Cannot decompress $name: $e',
      );
    }
    _expanded += out.length;
    return out.getBytes();
  }

  void close() => _input.closeSync();

  String _findMainPart() {
    final types = readText('[Content_Types].xml');
    if (types == null) {
      throw const ExtractionException(
        ExtractionErrors.docxCorrupted,
        '[Content_Types].xml is missing.',
      );
    }
    final override = RegExp(
      r'<Override\b[^>]*?PartName="([^"]+)"[^>]*?ContentType="([^"]+)"'
      r'|<Override\b[^>]*?ContentType="([^"]+)"[^>]*?PartName="([^"]+)"',
    );
    for (final m in override.allMatches(types)) {
      final part = m.group(1) ?? m.group(4)!;
      final type = m.group(2) ?? m.group(3)!;
      if (_mainTypes.contains(type)) {
        final name = part.startsWith('/') ? part.substring(1) : part;
        if (has(name)) return name;
      }
    }
    // Some producers leave out the override; fall back to the usual name.
    if (has('word/document.xml')) return 'word/document.xml';
    throw const ExtractionException(
      ExtractionErrors.docxCorrupted,
      'No main document part (word/document.xml) in the package.',
    );
  }
}

bool _isStrict(Uint8List main) {
  final n = main.length < 65536 ? main.length : 65536;
  return latin1
      .decode(main.sublist(0, n), allowInvalid: true)
      .contains('purl.oclc.org/ooxml/wordprocessingml/main');
}

/// Reads the first bytes and rejects anything that isn't a ZIP: password
/// protected DOCX and old .doc files are OLE compound files.
void _sniff(File file, int size) {
  final raf = file.openSync();
  try {
    final head = raf.readSync(8);
    if (head.length >= 4 &&
        head[0] == 0x50 &&
        head[1] == 0x4B &&
        head[2] == 0x03 &&
        head[3] == 0x04) {
      return;
    }
    const ole = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
    var isOle = head.length == 8;
    for (var i = 0; isOle && i < 8; i++) {
      if (head[i] != ole[i]) isOle = false;
    }
    if (isOle) {
      // OLE directory entry names are UTF-16LE; look for the stream names.
      raf.setPositionSync(0);
      final all = raf.readSync(size);
      if (_containsUtf16(all, 'EncryptedPackage')) {
        throw const ExtractionException(
          ExtractionErrors.docxEncrypted,
          'The document is password-protected.',
        );
      }
      if (_containsUtf16(all, 'WordDocument')) {
        throw const ExtractionException(
          ExtractionErrors.docxLegacyDoc,
          'This is an old Word file (.doc), not .docx.',
        );
      }
    }
    throw const ExtractionException(
      ExtractionErrors.docxCorrupted,
      'Not a DOCX file.',
    );
  } finally {
    raf.closeSync();
  }
}

bool _containsUtf16(Uint8List bytes, String text) {
  final pattern = <int>[
    for (final c in text.codeUnits) ...[c & 0xFF, c >> 8],
  ];
  outer:
  for (var i = 0; i + pattern.length <= bytes.length; i++) {
    if (bytes[i] != pattern[0]) continue;
    for (var j = 1; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) continue outer;
    }
    return true;
  }
  return false;
}

class _CapExceeded implements Exception {}

/// An in-memory output that stops decompression once [cap] bytes are
/// written, so a zip bomb never gets to allocate its full size.
class _CappedOutput extends OutputMemoryStream {
  _CappedOutput(this.cap);

  final int cap;

  /// Set once a write would pass [cap].
  bool exceeded = false;

  void _check(int more) {
    if (length + more > cap) {
      exceeded = true;
      throw _CapExceeded();
    }
  }

  @override
  void writeByte(int value) {
    _check(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _check(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeBackReference(int distance, int count) {
    _check(count);
    super.writeBackReference(distance, count);
  }

  @override
  void writeStream(InputStream stream) {
    _check(stream.length);
    super.writeStream(stream);
  }
}
