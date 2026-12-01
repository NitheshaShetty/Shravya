import '../pdfium_reader.dart';
import 'model.dart';

/// Characters to words (plan 4.4, D1).
///
/// A word ends at a space or line break PDFium reports, at a horizontal gap
/// wider than 0.3 x font size, when the text jumps backwards, or when the
/// baseline moves by more than 0.6 x font size. This joins text that PDFs draw
/// one character at a time.
///
/// Character boxes are PDFium's loose boxes (advance width), so letters inside
/// a word touch and a missing space shows as a clear gap. With tight glyph
/// boxes, narrow glyphs such as "." showed false gaps of about 0.25 x font
/// size; that is why the loose boxes are used.
List<Word> charsToWords(List<PdfChar> chars) {
  final words = <Word>[];
  var cur = <PdfChar>[];
  void flush() {
    if (cur.isNotEmpty) words.add(Word.fromChars(cur));
    cur = <PdfChar>[];
  }

  for (final c in chars) {
    if (c.isSpace || c.code == 0x09 || c.code == 0xA0 || c.code == 0x3000) {
      flush();
      continue;
    }
    if (cur.isNotEmpty) {
      final p = cur.last;
      final fs = _size(p) > _size(c) ? _size(p) : _size(c);
      final gap = c.box.left - p.box.right;
      final dy = (c.box.bottom - p.box.bottom).abs();
      // Backwards only when the character lies wholly left of the previous
      // one. Characters of one Devanagari syllable, or of a ligature such as
      // "Th", share or overlap a box and must stay in the same word.
      final jumpedBack = c.box.right <= p.box.left - 0.1 * fs;
      if (gap > 0.3 * fs || jumpedBack || dy > 0.6 * fs) flush();
    }
    cur.add(c);
  }
  flush();
  return words;
}

double _size(PdfChar c) => c.fontSize > 0 ? c.fontSize : c.box.height;

/// Words on (nearly) the same baseline, left to right: one visual row of the
/// page, which may cross columns.
class Row {
  Row(Word first) : words = [first], baseline = first.baseline;
  final List<Word> words;
  double baseline;
}

/// Groups words into rows by baseline, within 0.5 x font size (plan 4.4, D2).
/// Superscripts and subscripts stay on their row.
List<Row> wordsToRows(List<Word> words) {
  final sorted = [...words]..sort((a, b) => a.baseline.compareTo(b.baseline));
  final rows = <Row>[];
  for (final w in sorted) {
    Row? best;
    var bestDist = double.infinity;
    // Rows are created in baseline order, so only recent ones can match.
    for (var i = rows.length - 1; i >= 0 && i >= rows.length - 4; i--) {
      final r = rows[i];
      final tol = 0.5 * (w.fontSize < _rowSize(r) ? w.fontSize : _rowSize(r));
      final d = (r.baseline - w.baseline).abs();
      if (d <= tol && d < bestDist) {
        best = r;
        bestDist = d;
      }
    }
    if (best == null) {
      rows.add(Row(w));
    } else {
      best.words.add(w);
      best.baseline = median(best.words.map((x) => x.baseline));
    }
  }
  for (final r in rows) {
    r.words.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return rows;
}

double _rowSize(Row r) => median(r.words.map((w) => w.fontSize));

/// Splits each row into segments at horizontal gaps wider than
/// 2 x font size (separate table cells, or wide columns), and wherever a
/// column gutter lies between two words. Narrow gutters, such as the
/// 1.5 to 2 x font size gaps between the columns of an academic paper, are
/// only found this way.
List<List<Segment>> rowsToSegments(
  List<Row> rows, {
  List<({double start, double end})> gutters = const [],
}) => [for (final r in rows) _split(r.words, gutters)];

List<Segment> _split(
  List<Word> words,
  List<({double start, double end})> gutters,
) {
  final out = <Segment>[];
  var cur = <Word>[words.first];
  for (var i = 1; i < words.length; i++) {
    final p = cur.last, w = words[i];
    final fs = p.fontSize > w.fontSize ? p.fontSize : w.fontSize;
    // Split when the gap between the two words contains the middle of a
    // gutter. Words may reach into the band from either side: italic
    // overhang on the left, list bullets on the right.
    final acrossGutter = gutters.any((g) {
      final mid = (g.start + g.end) / 2;
      return p.box.right <= mid && w.box.left >= mid;
    });
    if (acrossGutter || w.box.left - p.box.right > 2.0 * fs) {
      out.add(Segment(cur));
      cur = [w];
    } else {
      cur.add(w);
    }
  }
  out.add(Segment(cur));
  return out;
}
