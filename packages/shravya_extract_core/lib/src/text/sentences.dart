/// The sentence-end rule shared by the extractors (ST-03 spec 4.3, ST-04
/// spec 3): `.`, `!`, `?` or the Devanagari danda `।`, then any closing
/// quotes or brackets, then whitespace. A full stop after a common
/// abbreviation (e.g., Dr., No.) or a single capital letter (an initial)
/// does not end a sentence.
library;

final _sentenceEnd = RegExp(r'''[.!?।][")'\]”’]*\s+''');
final _abbreviation = RegExp(
  r'(?:^|\s)(?:e\.g|i\.e|etc|vs|cf|approx|Dr|Mr|Mrs|Ms|Prof|St|No|Nos|Fig|Figs|'
  r'Vol|pp|p|Inc|Ltd|Co|Jr|Sr|Dept|Rs|[A-Z])\.$',
);

/// The positions in [text] where a new sentence starts: just after a
/// sentence end and the whitespace that follows it. In order. The end of
/// the text is not listed; callers treat it as a sentence end themselves.
Iterable<int> sentenceEnds(String text) sync* {
  for (final m in _sentenceEnd.allMatches(text)) {
    if (_abbreviation.hasMatch(text.substring(0, m.start + 1))) continue;
    yield m.end;
  }
}
