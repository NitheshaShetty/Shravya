import '../pdfium_reader.dart';
import 'blocks.dart';
import 'columns.dart';
import 'model.dart';
import 'tables.dart';
import 'words_and_lines.dart';

/// Runs the whole layout pipeline for one page (plan 4.4):
/// characters, words, rows, segments, tables, reading order, blocks.
///
/// [chars] are the page's characters after filtering (C4).
List<LayoutBlock> layoutPage(PdfPageText page, List<PdfChar> chars) {
  final words = charsToWords(chars);
  if (words.isEmpty) return const [];
  // Gutters are found from word positions first: gaps between words do not
  // line up from one line to the next, but a column gutter is empty all the
  // way down. Rows are then split wherever a gutter falls between two words.
  final wordSize = median(words.map((w) => w.fontSize));
  final gutters = findGutters(
    [
      for (final w in words) Segment([w]),
    ],
    page.width,
    wordSize,
  );
  final segmentRows = rowsToSegments(
    wordsToRows(words),
    gutters: [for (final g in gutters) (start: g.start, end: g.end)],
  );
  // Tables are found within each column, so a table in one column never
  // takes in the other column's text as an extra cell. Segments that cross
  // a gutter form their own group.
  int columnOf(Segment s) {
    if (gutters.any((g) => s.box.left < g.start && s.box.right > g.end)) {
      return -1;
    }
    return gutters.where((g) => g.end <= s.box.centerX).length;
  }

  final byColumn = <int, List<List<Segment>>>{};
  for (final row in segmentRows) {
    final parts = <int, List<Segment>>{};
    for (final s in row) {
      parts.putIfAbsent(columnOf(s), () => []).add(s);
    }
    parts.forEach((c, segs) => byColumn.putIfAbsent(c, () => []).add(segs));
  }
  final segments = [
    for (final rows in byColumn.values) ...mergeTableRows(rows),
  ];
  final body = BodyStyle.of(segments);
  final ordered = readingOrder(
    segments,
    page.width,
    body.fontSize,
    gutters: gutters,
  );
  return segmentsToBlocks(ordered, body);
}
