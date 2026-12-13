// ST-29 A2: Shravya's Hindi rules against espeak-ng on 200 words (spec 6:
// at least 95% the same, stress marks aside). espeak-ng is GPL and never
// in the app; its output is kept as a fixture, made on the PC.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/natural/hindi_phonemes.dart';

void main() {
  test('at least 95% of 200 words sound as espeak-ng says', () {
    final rows = [
      for (final l in File(
        'test/natural/fixtures/hindi_espeak_200.tsv',
      ).readAsLinesSync())
        if (l.isNotEmpty && !l.startsWith('#')) l.split('\t'),
    ];
    expect(rows, hasLength(200));
    final h = HindiPhonemes();
    String plain(String s) => s.replaceAll(RegExp('[ˈˌ]'), '');
    final wrong = <String>[];
    for (final [word, ref] in rows) {
      final mine = h.word(word);
      if (plain(mine) != plain(ref)) wrong.add('$word\t$ref\t$mine');
    }
    final share = (rows.length - wrong.length) / rows.length;
    if (wrong.isNotEmpty) {
      // ignore: avoid_print
      print(
        '${wrong.length} differ (word, espeak-ng, Shravya):\n${wrong.join('\n')}',
      );
    }
    expect(share, greaterThanOrEqualTo(0.95));
  });
}
