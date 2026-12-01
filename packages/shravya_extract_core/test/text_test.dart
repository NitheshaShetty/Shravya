import 'dart:io';

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

void main() {
  group('normalizeBlockText (spec 4.3)', () {
    final cases = <String, (String, int)>{
      'ﬁnal': ('final', 0),
      'oﬀer and ﬄuﬀy': ('offer and ffluffy', 0),
      'café': ('café', 0), // NFD becomes NFC
      'line one\nline two': ('line one line two', 0),
      '  lots   of\t\tspace  ': ('lots of space', 0),
      'bad � char': ('bad char', 1),
      'private  use': ('private use', 1),
      'nu\u0000ll': ('null', 1),
      'x² stays': ('x² stays', 0), // superscript kept: not NFKC
      '��': ('', 2),
    };
    cases.forEach((input, want) {
      test(input.replaceAll('\n', r'\n'), () {
        final r = normalizeBlockText(input);
        expect(r.text, want.$1);
        expect(r.unmapped, want.$2);
      });
    });
  });

  group('detectLanguage (plan 4.7)', () {
    test('English prose', () {
      expect(
        detectLanguage(
          'The app turns documents into audio so that people can listen '
          'while they walk. It uses the voices on the phone, and it is free.',
        ),
        'en',
      );
    });
    test('Hindi prose', () {
      expect(
        detectLanguage(
          'यह ऐप दस्ताव'
          'ेज़ों को ऑडि'
          'यो में बदलता '
          'है ताकि लोग '
          'चलते समय सुन '
          'सकें।',
        ),
        'hi',
      );
    });
    test('French prose is unknown', () {
      expect(
        detectLanguage(
          'Cette application transforme les documents en audio pour que les '
          'gens puissent couter pendant leurs trajets quotidiens.',
        ),
        'unknown',
      );
    });
    test('too little text is unknown', () {
      expect(detectLanguage('Page 4'), 'unknown');
    });
  });

  test('fingerprintFile matches the known SHA-256 of "abc"', () async {
    final dir = await Directory.systemTemp.createTemp('shravya_fp_');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/abc.txt')..writeAsStringSync('abc');
    expect(
      await fingerprintFile(f.path),
      'sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
}
