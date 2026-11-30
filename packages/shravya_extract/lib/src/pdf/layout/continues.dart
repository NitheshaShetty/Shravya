/// Paragraphs that run across a page break (spec 4.4, plan 4.6, D6).
library;

final _onlyNumber = RegExp(r'^(\d+|[ivxlcdm]+)$', caseSensitive: false);
final _endsSentence = RegExp(r'[.!?:]["”’)\]]?$');

/// Page numbers and other tiny blocks are skipped when choosing the last
/// block of a page and the first of the next: until ST-06 they are still
/// `body` blocks sitting between the two halves of a paragraph.
bool isTrivialBlock(String text) {
  final t = text.trim();
  return t.length <= 3 || _onlyNumber.hasMatch(t);
}

/// Whether a block ending with [last] continues into a block starting with
/// [next] on the following page.
///
/// True when [last] does not end a sentence, and [next] starts with a
/// lower-case letter, a closing bracket, a comma or semicolon, or a digit.
bool continuesInto(String last, String next) {
  final l = last.trimRight();
  final n = next.trimLeft();
  if (l.isEmpty || n.isEmpty || _endsSentence.hasMatch(l)) return false;
  final first = String.fromCharCode(n.runes.first);
  final isLower = first.toLowerCase() == first && first.toUpperCase() != first;
  return isLower || RegExp(r'^[)\],;\d]').hasMatch(first);
}

/// For each page boundary, the index of the block on the earlier page that
/// gets `continues: true`, or null. [pages] holds each page's block texts in
/// reading order. The result has one entry per page; the last is always null.
List<int?> continuationMarks(List<List<String>> pages) {
  final marks = List<int?>.filled(pages.length, null);
  for (var p = 0; p + 1 < pages.length; p++) {
    final lastIdx = _lastWhere(pages[p], (t) => !isTrivialBlock(t));
    final nextIdx = pages[p + 1].indexWhere((t) => !isTrivialBlock(t));
    if (lastIdx == null || nextIdx < 0) continue;
    if (continuesInto(pages[p][lastIdx], pages[p + 1][nextIdx])) {
      marks[p] = lastIdx;
    }
  }
  return marks;
}

int? _lastWhere(List<String> items, bool Function(String) test) {
  for (var i = items.length - 1; i >= 0; i--) {
    if (test(items[i])) return i;
  }
  return null;
}
