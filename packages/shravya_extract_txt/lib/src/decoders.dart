// Chunked text decoders for TXT files (ST-04 plan 2, 4.2). The file is read
// in pieces, and a character can be split between two pieces, so each
// decoder keeps the bytes it can't decode yet until the next piece arrives.
import 'dart:convert';

/// The encodings a TXT file can be read in (spec 4.1, Q1).
enum TxtEncoding { utf8, utf16le, utf16be, windows1252 }

/// Windows-1252 bytes 0x80 to 0x9F, where it differs from ISO-8859-1. The 5
/// bytes Windows-1252 leaves undefined (81, 8D, 8F, 90, 9D) keep their
/// ISO-8859-1 value, a control character; pass 1 rejects files holding them.
const windows1252High = <int>[
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F, //
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, //
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178, //
];

/// Decodes a byte stream piece by piece.
abstract class ChunkDecoder {
  /// Decodes [bytes], returning the text that is complete so far.
  String add(List<int> bytes);

  /// Ends the stream, returning whatever is left.
  String close();

  factory ChunkDecoder(TxtEncoding encoding) => switch (encoding) {
    TxtEncoding.utf8 => _Utf8Decoder(),
    TxtEncoding.utf16le => _Utf16Decoder(littleEndian: true),
    TxtEncoding.utf16be => _Utf16Decoder(littleEndian: false),
    TxtEncoding.windows1252 => _Windows1252Decoder(),
  };
}

class _Utf8Decoder implements ChunkDecoder {
  final _out = StringBuffer();
  // Malformed bytes become U+FFFD, which block normalisation drops. Pass 1
  // has already checked the file is valid UTF-8, so this is only a guard.
  late final ByteConversionSink _in = const Utf8Decoder(allowMalformed: true)
      .startChunkedConversion(StringConversionSink.fromStringSink(_out));

  @override
  String add(List<int> bytes) {
    _in.add(bytes);
    return _take();
  }

  @override
  String close() {
    _in.close();
    return _take();
  }

  String _take() {
    final s = _out.toString();
    _out.clear();
    return s;
  }
}

class _Utf16Decoder implements ChunkDecoder {
  _Utf16Decoder({required this.littleEndian});

  final bool littleEndian;
  int? _oddByte; // the first byte of a pair split between pieces
  int? _highSurrogate; // the first half of a surrogate pair at a piece end

  @override
  String add(List<int> bytes) {
    final units = <int>[];
    if (_highSurrogate != null) units.add(_highSurrogate!);
    _highSurrogate = null;
    var i = 0;
    if (_oddByte != null && bytes.isNotEmpty) {
      units.add(_unit(_oddByte!, bytes[0]));
      _oddByte = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      units.add(_unit(bytes[i], bytes[i + 1]));
    }
    if (i < bytes.length) _oddByte = bytes[i];
    if (units.isNotEmpty && units.last >= 0xD800 && units.last <= 0xDBFF) {
      _highSurrogate = units.removeLast();
    }
    return String.fromCharCodes(units);
  }

  int _unit(int a, int b) => littleEndian ? a | (b << 8) : (a << 8) | b;

  @override
  String close() {
    // A lone half pair or a stray last byte can't be decoded: dropped.
    _highSurrogate = null;
    _oddByte = null;
    return '';
  }
}

class _Windows1252Decoder implements ChunkDecoder {
  @override
  String add(List<int> bytes) {
    final codes = List<int>.filled(bytes.length, 0);
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i];
      codes[i] = b >= 0x80 && b <= 0x9F ? windows1252High[b - 0x80] : b;
    }
    return String.fromCharCodes(codes);
  }

  @override
  String close() => '';
}
