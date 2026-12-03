/// Scoring for the extraction corpus (ST-02 spec section 6, plan section 5).
/// Kept free of I/O so it can be unit-tested.
library;

/// Lower-case, collapse whitespace, trim.
String normForScore(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// Length of the longest common subsequence of [a] and [b], by UTF-16 unit.
int lcsLength(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  var prev = List<int>.filled(b.length + 1, 0);
  var cur = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    final ca = a.codeUnitAt(i - 1);
    for (var j = 1; j <= b.length; j++) {
      cur[j] = ca == b.codeUnitAt(j - 1)
          ? prev[j - 1] + 1
          : (prev[j] > cur[j - 1] ? prev[j] : cur[j - 1]);
    }
    final t = prev;
    prev = cur;
    cur = t;
  }
  return prev[b.length];
}

/// Share of the expected text found, in order, in the extracted text (0 to 1).
double completeness(String expected, String extracted) {
  final e = normForScore(expected);
  if (e.isEmpty) return 1;
  return lcsLength(e, normForScore(extracted)) / e.length;
}

/// Where [paragraph] starts in [extracted] at or after [from], or -1 when it
/// can't be found there. Matches on the first 40 characters, then on the
/// first 20.
int findParagraph(String paragraph, String extracted, [int from = 0]) {
  final p = normForScore(paragraph);
  final x = normForScore(extracted);
  for (final n in [40, 20]) {
    final probe = p.length <= n ? p : p.substring(0, n);
    if (probe.isEmpty) return -1;
    final i = x.indexOf(probe, from);
    if (i >= 0) return i;
  }
  return -1;
}

/// True when every paragraph that is found appears in the expected order.
/// At least two must be found for the order to mean anything; with fewer,
/// the page passes on order and completeness carries the judgement.
///
/// Each paragraph is looked for after the previous match, so repeated text
/// (two slides with the same title, list items with the same opening) is
/// matched in turn. A paragraph found only before the previous match is out
/// of order.
bool readingOrderOk(List<String> paragraphs, String extracted) {
  var pos = 0;
  for (final p in paragraphs) {
    final after = findParagraph(p, extracted, pos);
    if (after >= 0) {
      pos = after + 1;
      continue;
    }
    if (findParagraph(p, extracted) >= 0) return false;
  }
  return true;
}

String _letters(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

/// True when at least 90% of [paragraph]'s words (of 3 or more letters and
/// digits) are on [pageText]. Each word is looked for as its letters and
/// digits, with spaces and punctuation ignored on the page, so a space
/// inside a Hindi word or a comma between table cells does not count. Order
/// is not checked here (`readingOrderOk` does that); text from another page
/// fails, because its words are not there.
bool startsOnPage(String paragraph, String pageText) {
  final words = [
    for (final w in paragraph.split(RegExp(r'\s+')))
      if (_letters(w).length >= 3) _letters(w),
  ];
  if (words.isEmpty) return true;
  final page = _letters(pageText);
  final found = words.where(page.contains).length;
  return found >= 0.9 * words.length;
}

/// One scored ground-truth page.
class PageScore {
  PageScore({
    required this.page,
    required this.columns,
    required this.completeness,
    required this.orderOk,
    required this.labelOk,
    required this.expectedLabel,
    required this.actualLabel,
    this.paragraphsFound = 0,
    this.paragraphs = 0,
  });

  final int page;
  final int columns;
  final double completeness;
  final bool orderOk;
  final bool labelOk;
  final String? expectedLabel;
  final String? actualLabel;

  /// Expected paragraphs whose start is found on this page ([startsOnPage]),
  /// out of [paragraphs].
  final int paragraphsFound;
  final int paragraphs;

  /// Spec 6: every block on the correct page. The page's own text is at
  /// least 90% present on it, and every expected paragraph starts on it.
  ///
  /// The second part was added on 2026-12-03 (a follow-up from ST-03):
  /// `completeness` alone counts letters found in order anywhere on the
  /// page, which a long page can satisfy with the wrong text.
  bool get pageOk => completeness >= 0.90 && paragraphsFound == paragraphs;
}

/// Scores one ground-truth page against the extracted blocks' text for that
/// page and the extracted label.
PageScore scorePage({
  required int page,
  required int columns,
  required List<String> paragraphs,
  required String? expectedLabel,
  required String extractedText,
  required String? extractedLabel,
}) => PageScore(
  page: page,
  columns: columns,
  completeness: completeness(paragraphs.join(' '), extractedText),
  orderOk: readingOrderOk(paragraphs, extractedText),
  labelOk: expectedLabel == extractedLabel,
  expectedLabel: expectedLabel,
  actualLabel: extractedLabel,
  paragraphsFound: paragraphs
      .where((p) => startsOnPage(p, extractedText))
      .length,
  paragraphs: paragraphs.length,
);
