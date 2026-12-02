import 'dart:io';

import 'package:shravya_extract_txt/src/decoders.dart';
import 'package:shravya_extract_txt/src/paragraphs.dart';
import 'package:shravya_extract_txt/src/probe.dart';
import 'package:test/test.dart';

import 'support/txt_builder.dart';

String temp(List<int> bytes) {
  final dir = Directory.systemTemp.createTempSync('shravya_txt_');
  addTearDown(() => dir.deleteSync(recursive: true));
  return (File('${dir.path}/t.txt')..writeAsBytesSync(bytes)).path;
}

Future<List<String>> lines(List<int> bytes, {int piece = 7}) async {
  final path = temp(bytes);
  final probe = await probeFile(path);
  final out = <String>[];
  await readLines(path, probe, out.add, piece: piece);
  return out;
}

/// The events for [lines] as short strings: text, `|` for a paragraph end,
/// `#` for a page break.
List<String> events(List<String> lines, ParagraphMode mode) {
  final out = <String>[];
  final r = ParagraphReader(mode, (e) {
    out.add(switch (e) {
      LineText(:final text) => text,
      ParagraphEnd() => '|',
      PageBreak() => '#',
    });
  });
  for (final l in lines) {
    r.addLine(l);
  }
  r.close();
  return out;
}

void main() {
  group('D1: decode and split lines', () {
    test('mixed \\r\\n, \\n and \\r give the same lines', () async {
      final mixed = 'one\r\ntwo\nthree\rfour'.codeUnits;
      expect(await lines(mixed), ['one', 'two', 'three', 'four']);
    });

    test('\\r\\n split between two pieces is one line break', () async {
      // 'abc\r' then '\ndef': a piece of 4 bytes ends right after \r.
      expect(await lines('abc\r\ndef'.codeUnits, piece: 4), ['abc', 'def']);
    });

    test('every encoding, with the BOM skipped', () async {
      const text = 'Café £5.\nयह वाक्य है।\nLast';
      for (final e in [
        TxtEncoding.utf8,
        TxtEncoding.utf16le,
        TxtEncoding.utf16be,
      ]) {
        for (final bom in [true, false]) {
          final got = await lines(txtBytes(text, encoding: e, bom: bom));
          expect(got, text.split('\n'), reason: '${e.name} bom: $bom');
        }
      }
      final w = txtBytes('Café £5.\nLast', encoding: TxtEncoding.windows1252);
      expect(await lines([...w, 0xE9]), ['Café £5.', 'Lasté']);
    });
  });

  group('D2: paragraphs', () {
    test('blank-line mode joins lines until a blank line', () {
      expect(
        events([
          'First line',
          'second line.',
          '',
          'Next.',
          '   ',
          'Last.',
        ], ParagraphMode.blankLines),
        ['First line', 'second line.', '|', 'Next.', '|', 'Last.', '|'],
      );
    });

    test('line mode makes each line a paragraph', () {
      expect(events(['One', 'Two', '', 'Three'], ParagraphMode.lines), [
        'One', '|', 'Two', '|', 'Three', '|', //
      ]);
    });

    test('form feeds: at the start, mid-line and twice in a row', () {
      expect(
        events([
          '\fStart',
          'mid\fafter',
          '\f\f',
          'end',
        ], ParagraphMode.blankLines),
        ['#', 'Start', 'mid', '|', '#', 'after', '|', '#', '#', 'end', '|'],
      );
    });

    test('control characters are dropped and counted; tabs kept', () {
      final out = <String>[];
      final r = ParagraphReader(ParagraphMode.lines, (e) {
        if (e is LineText) out.add(e.text);
      });
      r.addLine('a\u0001b\u007Fc\td﻿');
      expect(out, ['abc\td']);
      expect(r.droppedControls, 3);
    });
  });
}
