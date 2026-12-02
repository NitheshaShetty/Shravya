import 'package:shravya_extract_txt/src/decoders.dart';
import 'package:test/test.dart';

import 'support/txt_builder.dart';

/// Decodes [bytes] in two pieces, split at [at].
String decodeSplit(List<int> bytes, TxtEncoding e, int at) {
  final d = ChunkDecoder(e);
  return d.add(bytes.sublist(0, at)) + d.add(bytes.sublist(at)) + d.close();
}

void main() {
  group('test builder (B2): bytes written out by hand', () {
    test('UTF-8, with and without a BOM', () {
      expect(txtBytes('é'), [0xC3, 0xA9]);
      expect(txtBytes('é', bom: true), [0xEF, 0xBB, 0xBF, 0xC3, 0xA9]);
    });
    test('UTF-16 LE and BE, with a BOM', () {
      expect(txtBytes('é', encoding: TxtEncoding.utf16le, bom: true), [
        0xFF, 0xFE, 0xE9, 0x00, //
      ]);
      expect(txtBytes('é', encoding: TxtEncoding.utf16be, bom: true), [
        0xFE, 0xFF, 0x00, 0xE9, //
      ]);
    });
    test('Windows-1252', () {
      expect(txtBytes('é£€“”', encoding: TxtEncoding.windows1252), [
        0xE9, 0xA3, 0x80, 0x93, 0x94, //
      ]);
    });
    test('line endings', () {
      expect(txtBytes('a\nb', newline: '\r\n'), [0x61, 0x0D, 0x0A, 0x62]);
    });
  });

  group('decoders (B3): the same text wherever a piece ends', () {
    const samples = {
      'English': 'Plain text, with a line.\nAnd another.',
      'accents': 'Café, naïve, £5 and “quotes” – done.',
      'Hindi': 'यह एक वाक्य है। दूसरा वाक्य।',
      'emoji': 'Smile 😀 and 👍 here.',
    };
    for (final e in TxtEncoding.values) {
      for (final MapEntry(key: name, value: text) in samples.entries) {
        // Windows-1252 has no Hindi or emoji.
        if (e == TxtEncoding.windows1252 &&
            name != 'English' &&
            name != 'accents') {
          continue;
        }
        test('${e.name}, $name', () {
          final bytes = txtBytes(text, encoding: e);
          for (var at = 0; at <= bytes.length; at++) {
            expect(decodeSplit(bytes, e, at), text, reason: 'split at $at');
          }
        });
      }
    }
  });
}
