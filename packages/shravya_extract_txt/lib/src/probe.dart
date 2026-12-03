// Pass 1 (ST-04 plan 4.1): one scan of the bytes, with no text built, that
// decides the encoding, rejects files that are not text, and chooses how
// paragraphs are found. Pass 2 then reads the file with these choices, so
// the output never changes halfway through.
import 'dart:io';

import 'package:meta/meta.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'decoders.dart';

/// How paragraphs are found (spec 4.2, Q2).
enum ParagraphMode {
  /// A blank line ends a paragraph; lines in between are joined.
  blankLines,

  /// Every line is its own paragraph (a file with few or no blank lines).
  lines,
}

/// What pass 1 decided.
@immutable
class ProbeResult {
  const ProbeResult({
    required this.encoding,
    required this.bomLength,
    required this.mode,
  });

  final TxtEncoding encoding;

  /// Bytes of byte order mark at the start of the file; 0 when none.
  final int bomLength;
  final ParagraphMode mode;
}

/// Bytes looked at to find UTF-16 without a BOM (plan 4.1, step 2).
const _headBytes = 4096;

/// Units (bytes, or UTF-16 code units) counted for the paragraph mode.
const _modeUnits = 64 * 1024;

/// Blank-line mode needs at least 1 blank line per this many text lines.
const _textLinesPerBlank = 40;

/// Windows-1252 leaves these bytes undefined (plan 4.1, step 5).
const _undefined1252 = {0x81, 0x8D, 0x8F, 0x90, 0x9D};

/// Scans a file in pieces. Call [add] for each piece in order, then
/// [finish]. Throws [ExtractionException] (`txt.unsupported` or
/// `txt.encoding`) from [finish] when the bytes are not usable text.
class Probe {
  final List<int> _head = [];
  bool _started = false;
  TxtEncoding? _bomEncoding;
  int _bomLength = 0;
  bool _utf16 = false;
  bool _littleEndian = false;
  int? _oddByte;

  // Counts over the whole file.
  int _units = 0;
  int _zeros = 0;
  int _controls = 0;
  bool _has1252Undefined = false;

  // UTF-8 check (plan 4.1, step 3).
  bool _utf8Valid = true;
  int _need = 0;

  /// Complete multi-byte UTF-8 characters seen so far.
  int _utf8Multi = 0;
  int _lo = 0x80, _hi = 0xBF;

  // Paragraph mode, over the first [_modeUnits] units.
  int _textLines = 0, _blankLines = 0;
  bool _lineHasText = false, _afterCr = false;

  /// Adds the next piece of the file.
  void add(List<int> bytes) {
    if (_started) {
      _scan(bytes, 0);
      return;
    }
    _head.addAll(bytes);
    if (_head.length >= _headBytes) _start();
  }

  /// Ends the scan and gives the decision.
  ProbeResult finish() {
    if (!_started) _start();
    if (_utf16 && _oddByte != null) _units++; // a stray last byte
    // The file ends inside a character. A file cut off (a broken download)
    // is still UTF-8 when it already held whole multi-byte characters; the
    // last, partial one is dropped as unmapped (ST-07 E3). Without them, it
    // may be Windows-1252 ending in an accented letter, so it is checked as
    // before.
    if (_need > 0 && _utf8Multi == 0) _utf8Valid = false;
    // The last line, when it has no line break after it.
    if (_units <= _modeUnits && _lineHasText) _textLines++;

    if (_zeros > 0 || _controls > _units ~/ 1000 + 2) {
      throw const ExtractionException(
        ExtractionErrors.txtUnsupported,
        'Not a text file: it holds zero bytes or many control characters.',
      );
    }
    final encoding =
        _bomEncoding ??
        (_utf16
            ? (_littleEndian ? TxtEncoding.utf16le : TxtEncoding.utf16be)
            : null) ??
        (_utf8Valid ? TxtEncoding.utf8 : null) ??
        (_has1252Undefined ? null : TxtEncoding.windows1252);
    if (encoding == null) {
      throw const ExtractionException(
        ExtractionErrors.txtEncoding,
        'Not valid UTF-8, and holds bytes Windows-1252 leaves undefined.',
      );
    }
    final blankLineMode =
        _blankLines > 0 && _blankLines * _textLinesPerBlank >= _textLines;
    return ProbeResult(
      encoding: encoding,
      bomLength: _bomLength,
      mode: blankLineMode ? ParagraphMode.blankLines : ParagraphMode.lines,
    );
  }

  void _start() {
    _started = true;
    final h = _head;
    if (h.length >= 3 && h[0] == 0xEF && h[1] == 0xBB && h[2] == 0xBF) {
      _bomEncoding = TxtEncoding.utf8;
      _bomLength = 3;
    } else if (h.length >= 2 && h[0] == 0xFF && h[1] == 0xFE) {
      _bomEncoding = TxtEncoding.utf16le;
      _bomLength = 2;
    } else if (h.length >= 2 && h[0] == 0xFE && h[1] == 0xFF) {
      _bomEncoding = TxtEncoding.utf16be;
      _bomLength = 2;
    } else {
      final pattern = _utf16Pattern(h);
      if (pattern != null) {
        _utf16 = true;
        _littleEndian = pattern;
      }
    }
    if (_bomEncoding == TxtEncoding.utf16le ||
        _bomEncoding == TxtEncoding.utf16be) {
      _utf16 = true;
      _littleEndian = _bomEncoding == TxtEncoding.utf16le;
    }
    _scan(h, _bomLength);
    _head.clear();
  }

  /// True for UTF-16 LE, false for BE, null when [h] is not UTF-16 by its
  /// pattern: the high byte of almost every pair is 00 (Latin) or 09
  /// (Devanagari), at least one is 00, and the other byte rarely is.
  static bool? _utf16Pattern(List<int> h) {
    final pairs = h.length ~/ 2;
    if (pairs < 2) return null;
    var evenHigh = 0, oddHigh = 0, evenZero = 0, oddZero = 0;
    for (var i = 0; i + 1 < h.length; i += 2) {
      final a = h[i], b = h[i + 1];
      if (a == 0 || a == 9) evenHigh++;
      if (b == 0 || b == 9) oddHigh++;
      if (a == 0) evenZero++;
      if (b == 0) oddZero++;
    }
    if (oddHigh >= 0.9 * pairs && evenHigh <= 0.1 * pairs && oddZero > 0) {
      return true; // LE: the high byte comes second
    }
    if (evenHigh >= 0.9 * pairs && oddHigh <= 0.1 * pairs && evenZero > 0) {
      return false;
    }
    return null;
  }

  void _scan(List<int> bytes, int from) {
    if (_utf16) {
      var i = from;
      if (_oddByte != null && i < bytes.length) {
        _unit(_pair(_oddByte!, bytes[i]));
        _oddByte = null;
        i++;
      }
      for (; i + 1 < bytes.length; i += 2) {
        _unit(_pair(bytes[i], bytes[i + 1]));
      }
      if (i < bytes.length) _oddByte = bytes[i];
      return;
    }
    // 8-bit: the hot loop of pass 1, kept cheap for big files (task H3).
    // Lines are counted only in the first [_modeUnits] bytes.
    final countTo = _units >= _modeUnits
        ? from
        : (from + _modeUnits - _units).clamp(from, bytes.length);
    for (var i = from; i < countTo; i++) {
      _line(bytes[i]);
    }
    _units += bytes.length - from;
    for (var i = from; i < bytes.length; i++) {
      final b = bytes[i];
      if (b < 0x80) {
        if (_need > 0) _utf8Valid = false;
        if (b < 0x20 || b == 0x7F) _low(b);
      } else {
        if (_utf8Valid) _utf8(b);
        if (b <= 0x9D && _undefined1252.contains(b)) _has1252Undefined = true;
      }
    }
  }

  /// Counts a zero or a control character.
  void _low(int u) {
    if (u == 0) {
      _zeros++;
    } else if ((u < 0x20 && u != 0x09 && u != 0x0A && u != 0x0C && u != 0x0D) ||
        u == 0x7F) {
      _controls++;
    }
  }

  /// Counts lines and blank lines, for the paragraph mode.
  void _line(int u) {
    if (u == 0x0A) {
      if (!_afterCr) _endLine();
      _afterCr = false;
    } else if (u == 0x0D) {
      _endLine();
      _afterCr = true;
    } else {
      _afterCr = false;
      if (u != 0x20 && u != 0x09 && u != 0x0C) _lineHasText = true;
    }
  }

  int _pair(int a, int b) => _littleEndian ? a | (b << 8) : (a << 8) | b;

  /// Counts one UTF-16 code unit.
  void _unit(int u) {
    _units++;
    if (u < 0x20 || u == 0x7F) _low(u);
    if (_units <= _modeUnits) _line(u);
  }

  void _endLine() {
    if (_lineHasText) {
      _textLines++;
    } else {
      _blankLines++;
    }
    _lineHasText = false;
  }

  void _utf8(int b) {
    if (_need > 0) {
      if (b < _lo || b > _hi) {
        _utf8Valid = false;
        return;
      }
      _lo = 0x80;
      _hi = 0xBF;
      if (--_need == 0) _utf8Multi++;
      return;
    }
    if (b < 0x80) return;
    if (b >= 0xC2 && b <= 0xDF) {
      _need = 1;
    } else if (b == 0xE0) {
      _need = 2;
      _lo = 0xA0;
    } else if ((b >= 0xE1 && b <= 0xEC) || b == 0xEE || b == 0xEF) {
      _need = 2;
    } else if (b == 0xED) {
      _need = 2;
      _hi = 0x9F; // no surrogates
    } else if (b == 0xF0) {
      _need = 3;
      _lo = 0x90;
    } else if (b >= 0xF1 && b <= 0xF3) {
      _need = 3;
    } else if (b == 0xF4) {
      _need = 3;
      _hi = 0x8F; // nothing past U+10FFFF
    } else {
      _utf8Valid = false; // a stray continuation byte, C0, C1, or F5 to FF
    }
  }
}

/// Size of each piece read from the file, in both passes.
const pieceBytes = 64 * 1024;

/// Runs pass 1 over the file at [path].
Future<ProbeResult> probeFile(String path, {CancelToken? cancel}) async {
  final probe = Probe();
  final f = await File(path).open();
  try {
    while (true) {
      final piece = await f.read(pieceBytes);
      if (piece.isEmpty) break;
      probe.add(piece);
      await cancel?.checkpoint();
    }
  } finally {
    await f.close();
  }
  return probe.finish();
}
