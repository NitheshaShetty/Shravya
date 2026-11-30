import 'model.dart';

/// Finds tables and turns each table row into one segment (plan 4.4, D5).
///
/// A table is 3 or more consecutive rows, each with 3 or more segments, whose
/// segments line up (by left edge, right edge or centre) in at least 3
/// positions with the row above, and whose cells are short: 4 words or fewer
/// on average. The last rule keeps multi-column text, whose rows also have 3
/// aligned segments, from being read as a table. Each such row becomes one
/// [Segment] with
/// [Segment.cells]. Every other row keeps its segments.
///
/// This runs before column detection, so the gaps between table cells are
/// never mistaken for gutters between text columns.
List<Segment> mergeTableRows(List<List<Segment>> rows) {
  final table = List<bool>.filled(rows.length, false);
  var i = 0;
  while (i < rows.length) {
    if (rows[i].length < 3) {
      i++;
      continue;
    }
    var j = i + 1;
    while (j < rows.length &&
        rows[j].length >= 3 &&
        _closeEnough(rows[j - 1], rows[j]) &&
        _alignedColumns(rows[j - 1], rows[j]) >= 3) {
      j++;
    }
    if (j - i >= 3 && _shortCells(rows.sublist(i, j))) {
      for (var k = i; k < j; k++) {
        table[k] = true;
      }
      i = j;
    } else {
      i++;
    }
  }
  return [
    for (var r = 0; r < rows.length; r++)
      if (table[r])
        Segment(
          [for (final s in rows[r]) ...s.words],
          cells: [for (final s in rows[r]) s.text],
        )
      else
        ...rows[r],
  ];
}

bool _shortCells(List<List<Segment>> rows) {
  final words = [
    for (final r in rows)
      for (final s in r) s.words.length.toDouble(),
  ];
  return median(words) <= 4;
}

bool _closeEnough(List<Segment> a, List<Segment> b) {
  final fs = median([...a, ...b].map((s) => s.fontSize));
  return (b.first.baseline - a.first.baseline).abs() <= 3.0 * fs;
}

int _alignedColumns(List<Segment> above, List<Segment> row) {
  var n = 0;
  for (final s in row) {
    final tol = 0.6 * s.fontSize;
    final hit = above.any(
      (a) =>
          (a.box.left - s.box.left).abs() <= tol ||
          (a.box.right - s.box.right).abs() <= tol ||
          (a.box.centerX - s.box.centerX).abs() <= tol,
    );
    if (hit) n++;
  }
  return n;
}
