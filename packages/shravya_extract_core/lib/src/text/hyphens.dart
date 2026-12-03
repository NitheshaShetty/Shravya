// Text cleanup helpers (ST-06 plan 4.2, 4.3): page numbers, and words split
// by a hyphen at a line end.

/// Digits in Latin or Devanagari script.
const _d = r'(?:[0-9]+|[०-९]+)';

/// Roman numerals: only the letters a page number uses.
const _r = r'(?:[ivxlcdm]+|[IVXLCDM]+)';

final _pageNumber = RegExp(
  '^(?:'
  // 12  xii  १२
  '$_d|$_r'
  // Page 12, page 12 of 120, Pg. 12, p. 12
  '|(?:Page|PAGE|page|Pg\\.?|pg\\.?|p\\.)\\s*$_d(?:\\s*(?:of|/)\\s*$_d)?'
  // 12 of 120, 12 / 120
  '|$_d\\s*(?:of|/)\\s*$_d'
  // - 12 -, – 12 –, — xii —
  '|[-–—]\\s*(?:$_d|$_r)\\s*[-–—]'
  // [12], (12)
  '|\\[\\s*$_d\\s*\\]|\\(\\s*$_d\\s*\\)'
  // पृष्ठ 12
  '|पृष्ठ\\s*$_d'
  r')$',
);

/// True when [text] is only a page number, in any common form ("12",
/// "Page 12", "page 12 of 120", "12 / 120", "- 12 -", "[12]", "xii",
/// "१२").
bool isPageNumber(String text) => _pageNumber.hasMatch(text.trim());

final _letterHyphenEnd = RegExp(r'\p{L}-$', unicode: true);
final _lowerStart = RegExp(r'^\p{Ll}', unicode: true);
final _upperOrDigitStart = RegExp(r'^[\p{Lu}\p{N}]', unicode: true);
final _singleLetterBeforeHyphen = RegExp(
  r'(?:^|[\s(\[“"‘])\p{L}-$',
  unicode: true,
);

/// How two lines meet at a line-end hyphen (ST-06 spec 4.4): the text that
/// goes between them, or null when there is no line-end hyphen to handle.
///
/// - "docu-" + "ment": the hyphen goes, no space (returns "" and the caller
///   drops the hyphen);
/// - "non-" + "English", "COVID-" + "19", "e-" + "mail": the hyphen stays,
///   no space;
/// - a soft hyphen (U+00AD) at the end: it goes, no space.
({bool dropHyphen})? _hyphenJoin(String line, String next) {
  final a = line.trimRight();
  final b = next.trimLeft();
  if (b.isEmpty) return null;
  if (a.endsWith('­')) return (dropHyphen: true);
  if (!_letterHyphenEnd.hasMatch(a)) return null;
  if (_lowerStart.hasMatch(b) && !_singleLetterBeforeHyphen.hasMatch(a)) {
    return (dropHyphen: true);
  }
  if (_lowerStart.hasMatch(b) || _upperOrDigitStart.hasMatch(b)) {
    return (dropHyphen: false);
  }
  return null;
}

/// PDFium reports a hyphen it found at a line end as U+0002 (seen on the
/// ST-06 fixtures, Linux and macOS). It is a hyphen.
String _pdfiumHyphen(String s) => s.replaceAll('\u0002', '-');

/// Joins a block's lines (ST-06 plan 4.3): with a space, except at a
/// line-end hyphen, where "docu-" + "ment" gives "document" and "non-" +
/// "English" gives "non-English".
///
/// Only the last part is looked at for each line, so a long block costs
/// time in line with its length (F2).
String joinLines(List<String> raw) {
  final parts = <String>[];
  for (final r in raw) {
    final line = _pdfiumHyphen(r).trim();
    if (line.isEmpty) continue;
    if (parts.isEmpty) {
      parts.add(line);
      continue;
    }
    final last = parts.last;
    final join = _hyphenJoin(last, line);
    if (join == null) {
      parts.add(line);
    } else {
      final kept = join.dropHyphen ? last.substring(0, last.length - 1) : last;
      parts.last = '$kept$line';
    }
  }
  return parts.join(' ');
}

/// A word split by a hyphen over a page break (ST-06 plan 4.3): the last
/// block of a page ends in a line-end hyphen and the next page's first body
/// block starts with the rest of the word. Returns the two new texts (the
/// rest of the word moved back to the first page), or null when there is
/// nothing to join. The second text may be empty: the caller then drops
/// that block.
(String, String)? joinAcrossPages(String rawLast, String next) {
  final last = _pdfiumHyphen(rawLast);
  final n = next.trimLeft();
  if (!_lowerStart.hasMatch(n)) return null;
  final join = _hyphenJoin(last, n);
  if (join == null) return null;
  final space = n.indexOf(' ');
  final fragment = space < 0 ? n : n.substring(0, space);
  final rest = space < 0 ? '' : n.substring(space + 1).trimLeft();
  final a = last.trimRight();
  final kept = join.dropHyphen ? a.substring(0, a.length - 1) : a;
  return ('$kept$fragment', rest);
}
