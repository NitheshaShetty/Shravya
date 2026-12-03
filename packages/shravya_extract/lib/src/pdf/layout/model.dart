import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart' show joinLines;

import '../pdfium_reader.dart';

/// Median of [values]; 0 for an empty list.
double median(Iterable<double> values) {
  final v = values.toList()..sort();
  if (v.isEmpty) return 0;
  final m = v.length ~/ 2;
  return v.length.isOdd ? v[m] : (v[m - 1] + v[m]) / 2;
}

Box unionBoxes(Iterable<Box> boxes) {
  var l = double.infinity, t = double.infinity;
  var r = double.negativeInfinity, b = double.negativeInfinity;
  for (final x in boxes) {
    if (x.left < l) l = x.left;
    if (x.top < t) t = x.top;
    if (x.right > r) r = x.right;
    if (x.bottom > b) b = x.bottom;
  }
  return Box(l, t, r, b);
}

/// A run of characters with no space or gap inside it.
@immutable
class Word {
  const Word({
    required this.text,
    required this.box,
    required this.fontSize,
    required this.fontWeight,
    required this.baseline,
  });

  factory Word.fromChars(List<PdfChar> chars) {
    final weights = <int, int>{};
    for (final c in chars) {
      weights[c.fontWeight] = (weights[c.fontWeight] ?? 0) + 1;
    }
    final weight = weights.entries
        .reduce((a, b) => b.value > a.value ? b : a)
        .key;
    final sizes = chars.map((c) => c.fontSize).where((s) => s > 0);
    return Word(
      text: String.fromCharCodes(chars.map((c) => c.code)),
      box: unionBoxes(chars.map((c) => c.box)),
      fontSize: sizes.isEmpty
          ? chars.map((c) => c.box.height).reduce((a, b) => a > b ? a : b)
          : median(sizes),
      fontWeight: weight,
      baseline: median(chars.map((c) => c.box.bottom)),
    );
  }

  final String text;
  final Box box;

  /// Median character font size, in points.
  final double fontSize;

  /// Most common character weight (-1 when unknown).
  final int fontWeight;

  /// Median character bottom: close to the baseline, robust to descenders.
  final double baseline;

  @override
  String toString() => text;
}

/// Words on one baseline with no large gap between them: one line of one
/// column, or one table cell row before table detection merges it.
@immutable
class Segment {
  Segment(this.words, {this.cells})
    : box = unionBoxes(words.map((w) => w.box)),
      fontSize = median(words.map((w) => w.fontSize)),
      fontWeight = _dominantWeight(words),
      baseline = median(words.map((w) => w.baseline));

  final List<Word> words;

  /// Set when this segment is a whole table row (plan 4.4): one entry per cell.
  final List<String>? cells;

  final Box box;
  final double fontSize;
  final int fontWeight;
  final double baseline;

  bool get isTableRow => cells != null;

  String get text => cells?.join(', ') ?? words.map((w) => w.text).join(' ');

  static int _dominantWeight(List<Word> words) {
    final byLen = <int, int>{};
    for (final w in words) {
      byLen[w.fontWeight] = (byLen[w.fontWeight] ?? 0) + w.text.length;
    }
    return byLen.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  @override
  String toString() => text;
}

/// A block before it becomes an ST-01 [Block]: paragraph, list item, table
/// row or heading-like line, plus the font facts ST-05 needs (plan 4.4, D7).
@immutable
class LayoutBlock {
  LayoutBlock(this.lines, {required this.kind, required this.headingLike})
    : box = unionBoxes(lines.map((l) => l.box)),
      fontSize = median(lines.map((l) => l.fontSize)),
      fontWeight = lines.first.fontWeight;

  final List<Segment> lines;

  /// `paragraph` or `listItem` in ST-02 (spec 4.2).
  final BlockKind kind;

  /// Short, bold or larger than body text. A heading candidate for ST-05.
  final bool headingLike;

  final Box box;

  /// Dominant font size and weight, kept outside the ST-01 map for ST-05.
  final double fontSize;
  final int fontWeight;

  bool get isTableRow => lines.length == 1 && lines.first.isTableRow;

  /// Raw text, before normalisation: lines joined by spaces, except at a
  /// line-end hyphen ("docu-" + "ment" gives "document", ST-06 spec 4.4).
  String get text => joinLines([for (final l in lines) l.text]);

  @override
  String toString() => '[${kind.name}${headingLike ? ' H' : ''}] $text';
}
