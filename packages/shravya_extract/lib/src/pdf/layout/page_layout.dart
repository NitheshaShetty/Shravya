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
  final segments = mergeTableRows(segmentRows);
  final body = BodyStyle.of(segments);
  final ordered = readingOrder(
    segments,
    page.width,
    body.fontSize,
    gutters: gutters,
  );
  return segmentsToBlocks(ordered, body);
}
