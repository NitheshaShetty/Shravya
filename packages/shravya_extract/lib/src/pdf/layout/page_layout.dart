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
  final segmentRows = rowsToSegments(wordsToRows(words));
  final segments = mergeTableRows(segmentRows);
  final body = BodyStyle.of(segments);
  final ordered = readingOrder(segments, page.width, body.fontSize);
  return segmentsToBlocks(ordered, body);
}
