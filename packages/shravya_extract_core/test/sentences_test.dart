import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:test/test.dart';

/// The text of each sentence, cut at [sentenceEnds].
List<String> split(String text) {
  final parts = <String>[];
  var from = 0;
  for (final at in sentenceEnds(text)) {
    parts.add(text.substring(from, at));
    from = at;
  }
  parts.add(text.substring(from));
  return parts;
}

void main() {
  test('each mark ends a sentence', () {
    expect(split('One. Two! Three? चार। Five'), [
      'One. ',
      'Two! ',
      'Three? ',
      'चार। ',
      'Five',
    ]);
  });

  test('closing quotes and brackets belong to the sentence', () {
    expect(split('He said "go." Then (it ended.) Next’s ‘done.’ Last'), [
      'He said "go." ',
      'Then (it ended.) ',
      'Next’s ‘done.’ ',
      'Last',
    ]);
  });

  test('whitespace after the mark is needed; the end is not listed', () {
    expect(sentenceEnds('Pi is 3.14 today.'), isEmpty);
    expect(sentenceEnds('A.b.c and x.y'), isEmpty);
    expect(split('Ends here.\nNew line'), ['Ends here.\n', 'New line']);
  });

  test('abbreviations and initials do not end a sentence', () {
    expect(split('See e.g. the list. Dr. Rao came. J. Smith wrote. End'), [
      'See e.g. the list. ',
      'Dr. Rao came. ',
      'J. Smith wrote. ',
      'End',
    ]);
  });
}
