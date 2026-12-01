import '../pdfium_reader.dart';
import 'blocks.dart';
import 'columns.dart';
import 'model.dart';
import 'tables.dart';
import 'words_and_lines.dart';

/// Runs the whole layout pipeline for one page (plan 4.4):
/// characters, words, bands, rows, segments, tables, reading order, blocks.
///
/// [chars] are the page's characters after filtering (C4).
List<LayoutBlock> layoutPage(PdfPageText page, List<PdfChar> chars) {
  final words = charsToWords(chars);
  if (words.isEmpty) return const [];
  final wordSize = median(words.map((w) => w.fontSize));

  // The page is cut into horizontal bands wherever no word appears anywhere
  // across its width for at least 2.5 x font size: a figure, its caption and
  // the body text are separate bands. Columns are found within each band, so
  // a figure's labels never hide the gutter of the text below it. Ordinary
  // paragraph spacing (about 1 x font size) never cuts a band.
  final ordered = <OrderedSegment>[];
  final allSegments = <Segment>[];
  var groupOffset = 0;
  for (final band in _bands(words, 2.5 * wordSize)) {
    final segments = _bandSegments(band, page.width);
    allSegments.addAll(segments.$1);
    for (final o in segments.$2) {
      ordered.add(OrderedSegment(o.segment, o.group + groupOffset));
    }
    groupOffset = ordered.isEmpty
        ? groupOffset
        : ordered.map((o) => o.group).reduce((a, b) => a > b ? a : b) + 1;
  }
  return segmentsToBlocks(ordered, BodyStyle.of(allSegments));
}

/// Groups words into horizontal bands separated by empty vertical gaps
/// larger than [minGap], top to bottom.
List<List<Word>> _bands(List<Word> words, double minGap) {
  final byTop = [...words]..sort((a, b) => a.box.top.compareTo(b.box.top));
  final bands = <List<Word>>[];
  var current = <Word>[];
  var bottom = double.negativeInfinity;
  for (final w in byTop) {
    if (current.isNotEmpty && w.box.top - bottom > minGap) {
      bands.add(current);
      current = <Word>[];
    }
    current.add(w);
    if (w.box.bottom > bottom) bottom = w.box.bottom;
  }
  if (current.isNotEmpty) bands.add(current);
  return bands;
}

/// Lays out one band: gutters, rows, segments, tables and reading order.
/// Returns the band's segments and their reading order (groups from 0).
(List<Segment>, List<OrderedSegment>) _bandSegments(
  List<Word> words,
  double pageWidth,
) {
  // Gutters are found from word positions first: gaps between words do not
  // line up from one line to the next, but a column gutter is empty all the
  // way down. Rows are then split wherever a gutter falls between two words.
  final wordSize = median(words.map((w) => w.fontSize));
  final rows = wordsToRows(words);
  // Only words in real lines of text (5 or more words) vote: figure labels
  // are short, scattered, and would otherwise fill the gutter band.
  final textWords = [
    for (final seg in rowsToSegments(rows).expand((r) => r))
      if (seg.words.length >= 5) ...seg.words,
  ];
  final gutters = findGutters(
    [
      for (final w in textWords.length >= 20 ? textWords : words) Segment([w]),
    ],
    pageWidth,
    wordSize,
  ).where((g) => _separatesText(g, rows)).toList();
  final segmentRows = rowsToSegments(
    rows,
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
  final ordered = readingOrder(
    segments,
    pageWidth,
    BodyStyle.of(segments).fontSize,
    gutters: gutters,
  );
  return (segments, ordered);
}

/// A gutter separates text columns only when at least one side holds real
/// lines of text. When the segments on both sides are short (4 words or
/// fewer by median, the table rule), the band is the space between the
/// columns of a table, and splitting there would break the table apart.
bool _separatesText(Gutter g, List<Row> rows) {
  // Judge on segments split at this gutter: before splitting, the lines of
  // two narrow columns are merged and would count on neither side.
  final segments = rowsToSegments(
    rows,
    gutters: [(start: g.start, end: g.end)],
  ).expand((r) => r).toList();
  final left = [
    for (final s in segments)
      if (s.box.right <= g.start + 1) s.words.length.toDouble(),
  ];
  final right = [
    for (final s in segments)
      if (s.box.left >= g.end - 1) s.words.length.toDouble(),
  ];
  if (left.isEmpty || right.isEmpty) return false;
  return median(left) > 4 || median(right) > 4;
}
