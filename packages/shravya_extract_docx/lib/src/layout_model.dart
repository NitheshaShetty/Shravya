import 'blocks.dart';
import 'section_props.dart';

/// Tunable constants of the page estimate (plan 4.4, tuned in task H1
/// against Word's own page breaks, never against a single file).
class LayoutTuning {
  const LayoutTuning({
    this.latinCharEm = 0.5,
    this.devanagariCharEm = 0.6,
    this.lineHeightFactor = 1.17,
    this.cellPaddingPt = 10.8,
    this.rowPaddingPt = 2,
    this.missingMarkFactor = 1.5,
  });

  /// With Word's layout: when the text since the last page start is
  /// estimated at more than this many pages, Word left out a mark (it does
  /// not always record one), so a new page starts.
  final double missingMarkFactor;

  /// Average character width as a share of the font size.
  final double latinCharEm;
  final double devanagariCharEm;

  /// Single line height as a share of the font size (Word's "auto" lines).
  final double lineHeightFactor;

  /// Left plus right cell margins in a table (Word's default 0.08" each).
  final double cellPaddingPt;
  final double rowPaddingPt;
}

/// Estimates how much vertical space blocks take on a page (plan 4.4, D4).
class LayoutModel {
  const LayoutModel([this.tuning = const LayoutTuning()]);

  final LayoutTuning tuning;

  /// Line height in points for [b] at its own font size.
  double lineHeight(DocBlock b) {
    final s = b.style;
    return switch (s.lineRule) {
      'exact' => s.lineTwips / 20,
      'atLeast' => _max(
        s.lineTwips / 20,
        b.fontSizePt * tuning.lineHeightFactor,
      ),
      _ => b.fontSizePt * tuning.lineHeightFactor * (s.lineTwips / 240),
    };
  }

  /// Characters that fit on one line of [b] in section [s].
  int charsPerLine(DocBlock b, SectionProps s, {double? widthPt}) {
    final indent = (b.style.indentLeft + b.style.indentRight) / 20;
    final width = _max((widthPt ?? s.columnWidthPt) - indent, 36);
    final em = _isDevanagari(b.text)
        ? tuning.devanagariCharEm
        : tuning.latinCharEm;
    final n = (width / (em * b.fontSizePt)).floor();
    return n < 1 ? 1 : n;
  }

  /// Lines needed for [chars] characters at [perLine] per line.
  int linesFor(int chars, int perLine) =>
      chars <= 0 ? 1 : (chars + perLine - 1) ~/ perLine;

  double spaceBefore(DocBlock b) => b.style.spaceBefore / 20;
  double spaceAfter(DocBlock b) => b.style.spaceAfter / 20;

  /// Height of [text] as a paragraph in [b]'s style, with its spacing.
  double paragraphHeight(DocBlock b, String text, SectionProps s) =>
      spaceBefore(b) +
      linesFor(text.length, charsPerLine(b, s)) * lineHeight(b) +
      spaceAfter(b);

  /// Height of a whole block: a paragraph, or a table row (its tallest
  /// cell). An empty paragraph still takes one line.
  double blockHeight(DocBlock b, SectionProps s) {
    final cells = b.cells;
    if (cells == null) return paragraphHeight(b, b.text, s);
    final fallbackWidth = s.columnWidthPt / (cells.isEmpty ? 1 : cells.length);
    var lines = 1;
    for (final c in cells) {
      final w = (c.widthTwips == null || c.widthTwips! <= 0)
          ? fallbackWidth
          : c.widthTwips! / 20;
      final perLine = charsPerLine(
        b,
        s,
        widthPt: _max(w - tuning.cellPaddingPt, 18),
      );
      final n = linesFor(c.chars, perLine) + (c.paragraphs - 1);
      if (n > lines) lines = n;
    }
    return lines * lineHeight(b) + tuning.rowPaddingPt;
  }

  /// How many characters of [b] fit in [heightPt] (including its space
  /// before), for splitting a paragraph across pages.
  int charsThatFit(DocBlock b, double heightPt, SectionProps s) {
    final lines = ((heightPt - spaceBefore(b)) / lineHeight(b)).floor();
    return lines <= 0 ? 0 : lines * charsPerLine(b, s);
  }
}

double _max(double a, double b) => a > b ? a : b;

bool _isDevanagari(String text) {
  var dev = 0;
  var letters = 0;
  for (final r in text.runes.take(200)) {
    if (r >= 0x0900 && r <= 0x097F) dev++;
    if (r > 0x40) letters++;
  }
  return letters > 0 && dev * 2 > letters;
}
