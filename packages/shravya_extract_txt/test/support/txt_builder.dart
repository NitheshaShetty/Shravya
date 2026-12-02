// Writes test text files in any supported encoding (ST-04 task B2).
import 'dart:convert';

import 'package:shravya_extract_txt/src/decoders.dart';

/// [text] as the bytes of a TXT file. Each `\n` in [text] is written as
/// [newline]. [bom] puts the encoding's byte order mark first (not for
/// Windows-1252, which has none).
List<int> txtBytes(
  String text, {
  TxtEncoding encoding = TxtEncoding.utf8,
  bool bom = false,
  String newline = '\n',
}) {
  final s = text.replaceAll('\n', newline);
  switch (encoding) {
    case TxtEncoding.utf8:
      return [
        if (bom) ...[0xEF, 0xBB, 0xBF],
        ...utf8.encode(s),
      ];
    case TxtEncoding.utf16le:
    case TxtEncoding.utf16be:
      final le = encoding == TxtEncoding.utf16le;
      final out = <int>[
        if (bom) ...(le ? [0xFF, 0xFE] : [0xFE, 0xFF]),
      ];
      for (final u in s.codeUnits) {
        out.addAll(le ? [u & 0xFF, u >> 8] : [u >> 8, u & 0xFF]);
      }
      return out;
    case TxtEncoding.windows1252:
      if (bom) throw ArgumentError('Windows-1252 has no byte order mark.');
      return [for (final r in s.runes) _cp1252(r)];
  }
}

int _cp1252(int rune) {
  if (rune < 0x80 || (rune >= 0xA0 && rune <= 0xFF)) return rune;
  final i = windows1252High.indexOf(rune);
  if (i < 0) {
    throw ArgumentError('U+${rune.toRadixString(16)} is not in Windows-1252.');
  }
  return 0x80 + i;
}
