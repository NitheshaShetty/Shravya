import 'dart:convert';

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_txt/src/decoders.dart';
import 'package:shravya_extract_txt/src/probe.dart';
import 'package:test/test.dart';

import 'support/txt_builder.dart';

/// Runs pass 1 over [bytes], fed in pieces of [piece] bytes.
ProbeResult probe(List<int> bytes, {int piece = 1000}) {
  final p = Probe();
  for (var i = 0; i < bytes.length; i += piece) {
    p.add(
      bytes.sublist(i, i + piece < bytes.length ? i + piece : bytes.length),
    );
  }
  return p.finish();
}

Matcher throwsCode(String code) =>
    throwsA(isA<ExtractionException>().having((e) => e.code, 'code', code));

const english = 'The quick brown fox jumps over the lazy dog.\n';
const hindi = 'यह एक छोटा वाक्य है। यह दूसरा वाक्य है।\n';

void main() {
  group('C1: BOM and UTF-16 without a BOM', () {
    test('each BOM decides the encoding and is skipped', () {
      final u8 = probe(txtBytes(english, bom: true));
      expect((u8.encoding, u8.bomLength), (TxtEncoding.utf8, 3));
      for (final e in [TxtEncoding.utf16le, TxtEncoding.utf16be]) {
        final r = probe(txtBytes(english, encoding: e, bom: true));
        expect((r.encoding, r.bomLength), (e, 2));
      }
    });

    test('UTF-16 without a BOM, English and Hindi, both byte orders', () {
      for (final text in [english * 20, hindi * 20]) {
        for (final e in [TxtEncoding.utf16le, TxtEncoding.utf16be]) {
          final r = probe(txtBytes(text, encoding: e));
          expect((r.encoding, r.bomLength), (e, 0), reason: '$e');
        }
      }
    });

    test('plain ASCII and Hindi UTF-8 stay UTF-8', () {
      expect(probe(utf8.encode(english * 50)).encoding, TxtEncoding.utf8);
      expect(probe(utf8.encode(hindi * 50)).encoding, TxtEncoding.utf8);
      expect(probe(utf8.encode('Hi')).encoding, TxtEncoding.utf8);
    });

    test('an empty file is UTF-8', () {
      expect(probe([]).encoding, TxtEncoding.utf8);
    });
  });

  group('C2: UTF-8 check, binary check, Windows-1252 (Q1)', () {
    test('ST-07 E3: UTF-8 cut off inside its last character is UTF-8', () {
      final hindi = utf8.encode('यह एक छोटा वाक्य है।');
      expect(
        probe(hindi.sublist(0, hindi.length - 1)).encoding,
        TxtEncoding.utf8,
      );
      // Without whole multi-byte characters before it, the end could be a
      // Windows-1252 accent: "café" in Windows-1252 ends in E9.
      expect(probe([...'café'.codeUnits]).encoding, TxtEncoding.windows1252);
    });

    test('overlong and surrogate sequences are not UTF-8', () {
      // C0 AF: overlong "/". ED A0 80: a surrogate. F4 A0 80 80: past U+10FFFF.
      for (final bad in [
        [0xC0, 0xAF],
        [0xED, 0xA0, 0x80],
        [0xF4, 0xA0, 0x80, 0x80],
        [0xE2, 0x82], // cut short at the end of the file
      ]) {
        final bytes = [...utf8.encode('Text '), ...bad];
        expect(probe(bytes).encoding, TxtEncoding.windows1252, reason: '$bad');
      }
    });

    test('a Windows-1252 file with £, é and curly quotes', () {
      final bytes = txtBytes(
        '“Café” costs £5 – naïve.\n' * 10,
        encoding: TxtEncoding.windows1252,
      );
      expect(probe(bytes).encoding, TxtEncoding.windows1252);
    });

    test('one bad byte 3 MB into a UTF-8 file is found', () {
      final good = utf8.encode(english * 70000); // about 3.2 MB
      final bytes = [...good, 0xA3, ...utf8.encode(' five pounds.\n')];
      expect(probe(bytes, piece: pieceBytes).encoding, TxtEncoding.windows1252);
      expect(probe(good, piece: pieceBytes).encoding, TxtEncoding.utf8);
    });

    test('a PNG and a ZIP are not text', () {
      const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00];
      const zip = [0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00, 0x08, 0x00];
      for (final b in [png, zip]) {
        expect(
          () => probe([...b, ...utf8.encode(english * 5)]),
          throwsCode(ExtractionErrors.txtUnsupported),
        );
      }
    });

    test('many control characters are not text; a few are allowed', () {
      final noisy = [
        for (var i = 0; i < 100; i++) ...[
          ...utf8.encode('ab'),
          if (i % 10 == 0) 0x01,
        ],
      ];
      expect(() => probe(noisy), throwsCode(ExtractionErrors.txtUnsupported));
      final fine = [...utf8.encode(english * 50), 0x1B, 0x07];
      expect(probe(fine).encoding, TxtEncoding.utf8);
    });

    test('invalid UTF-8 holding byte 81 gives txt.encoding', () {
      final bytes = [...utf8.encode('Text '), 0x81, 0xC0, 0x20];
      expect(() => probe(bytes), throwsCode(ExtractionErrors.txtEncoding));
    });
  });

  group('C3: paragraph mode (Q2)', () {
    String wrapped(int paragraphs, int linesEach) => [
      for (var p = 0; p < paragraphs; p++)
        List.filled(
          linesEach,
          'A line of wrapped text in a paragraph',
        ).join('\n'),
    ].join('\n\n');

    test('wrapped text with blank lines: blank-line mode', () {
      expect(probe(utf8.encode(wrapped(20, 6))).mode, ParagraphMode.blankLines);
    });

    test('no blank lines: line mode', () {
      expect(probe(utf8.encode(english * 30)).mode, ParagraphMode.lines);
    });

    test('1 blank line in 100 lines: line mode', () {
      final text = '${english * 50}\n${english * 50}';
      expect(probe(utf8.encode(text)).mode, ParagraphMode.lines);
    });

    test('blank lines holding spaces or tabs count as blank', () {
      final text = wrapped(10, 3).replaceAll('\n\n', '\n  \t \n');
      expect(probe(utf8.encode(text)).mode, ParagraphMode.blankLines);
    });

    test('\\r\\n and \\r line endings count the same as \\n', () {
      for (final nl in ['\r\n', '\r']) {
        final bytes = txtBytes(wrapped(20, 6), newline: nl);
        expect(probe(bytes).mode, ParagraphMode.blankLines, reason: nl);
      }
      final lines = txtBytes(english * 30, newline: '\r\n');
      expect(probe(lines).mode, ParagraphMode.lines);
    });

    test('UTF-16 files are counted by code unit', () {
      final bytes = txtBytes(wrapped(20, 6), encoding: TxtEncoding.utf16le);
      expect(probe(bytes).mode, ParagraphMode.blankLines);
    });
  });
}
