// Section numbering (ST-05 plan 4.2): how deep a numbered heading sits, from
// its number alone. "2" is level 1, "2.1" level 2, "2.1.3" level 3;
// "Chapter 4", "Part II", "Appendix A" and "अध्याय ४" are level 1.

const _digits = r'(?:[0-9]{1,2}|[०-९]{1,2})';
const _roman = r'(?:[IVXLC]{1,8}|[ivxlc]{1,8})';

/// "2", "2.1", "2.1.3" (also "2." and "2)"), followed by a space and a word
/// that starts with a capital or a Devanagari letter.
final _numbered = RegExp(
  '^($_digits(?:\\.$_digits)*)[.)]?\\s+[A-Z\\u0900-\\u097F]',
);

/// "A.2 Title", "B.1.3 Title": a capital letter, then one or more ".n".
final _appendixNumbered = RegExp(
  '^([A-H](?:\\.$_digits)+)\\.?\\s+[A-Z\\u0900-\\u097F]',
);

/// "IV. Results" or "IV Results".
final _romanNumbered = RegExp('^[IVXLC]{1,6}\\.?\\s+[A-Z]');

/// "Chapter 4", "Part II", "Book 3", "Appendix A", "Section 2", "अध्याय ४",
/// "भाग २".
final _named = RegExp(
  '^(?:Chapter|CHAPTER|Part|PART|Book|BOOK|Section|SECTION|अध्याय|भाग)'
  '\\s+(?:$_digits|$_roman)(?![\\p{L}\\p{N}])'
  '|^(?:Appendix|APPENDIX)\\s+(?:[A-Z]|$_digits|$_roman)(?![\\p{L}\\p{N}])',
  unicode: true,
);

/// TXT chapter lines (ST-05 spec 4.5): "Chapter", "Part", "Book" (title case
/// or capitals) or "अध्याय", then a number or a Roman numeral.
final _chapterLine = RegExp(
  '^(?:Chapter|CHAPTER|Part|PART|Book|BOOK|अध्याय)\\s+(?:[0-9]+|[०-९]+|$_roman)'
  '(?![\\p{L}\\p{N}])',
  unicode: true,
);

/// The section level [title]'s numbering gives (1 to 3), or null when it
/// has no section numbering.
int? sectionNumbering(String title) {
  final t = title.trim();
  if (_named.hasMatch(t) || _romanNumbered.hasMatch(t)) return 1;
  // Appendix numbering "A.2", "B.1.3". A lone "A Title" is not numbering:
  // "A" is also a word.
  final a = _appendixNumbered.firstMatch(t);
  if (a != null) {
    final depth = '.'.allMatches(a.group(1)!).length + 1;
    return depth > 3 ? 3 : depth;
  }
  final m = _numbered.firstMatch(t);
  if (m == null) return null;
  final depth = '.'.allMatches(m.group(1)!).length + 1;
  return depth > 3 ? 3 : depth;
}

/// The longest TXT chapter line, in words (ST-05 spec 4.5; 8 until the G2
/// decision of 2026-12-03, for long titles such as Moby Dick's).
const maxChapterLineWords = 20;

/// True when [paragraph] is a TXT chapter line: at most 20 words, starting
/// with a chapter word and a number (ST-05 spec 4.5).
bool isChapterLine(String paragraph) {
  final t = paragraph.trim();
  if (t.isEmpty || t.split(RegExp(r'\s+')).length > maxChapterLineWords) {
    return false;
  }
  return _chapterLine.hasMatch(t);
}
