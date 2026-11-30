import 'package:shravya_extract/shravya_extract.dart';

/// A line of synthetic text to place on a page.
class L {
  const L(
    this.text,
    this.x,
    this.baseline, {
    this.fs = 10,
    this.weight = 400,
    this.charWidth,
  });
  final String text;
  final double x;
  final double baseline;
  final double fs;
  final int weight;

  /// Advance per character; defaults to 0.5 x font size.
  final double? charWidth;
}

/// Places characters like a simple monospaced font: each character is
/// 0.5 x font size wide, from baseline - 0.7 x font size to the baseline.
List<PdfChar> typeset(L line) {
  final w = line.charWidth ?? 0.5 * line.fs;
  final out = <PdfChar>[];
  var x = line.x;
  for (final code in line.text.runes) {
    out.add(
      PdfChar(
        code: code,
        box: Box(x, line.baseline - 0.7 * line.fs, x + w, line.baseline),
        fontSize: line.fs,
        fontWeight: line.weight,
        renderMode: RenderMode.fill,
        fill: 0xFF000000,
        angle: 0,
        generated: false,
        unmapped: false,
      ),
    );
    x += w;
  }
  return out;
}

/// Characters for several lines, in the order given (content order).
List<PdfChar> typesetAll(List<L> lines) => [
  for (final l in lines) ...typeset(l),
];

/// A US Letter page holding [chars].
PdfPageText page(List<PdfChar> chars) => PdfPageText(
  index: 0,
  width: 612,
  height: 792,
  rotation: 0,
  chars: chars,
  backgrounds: const [],
);

/// Runs the full layout and returns each block's text.
List<String> blockTexts(List<L> lines) {
  final chars = typesetAll(lines);
  return layoutPage(page(chars), chars).map((b) => b.text).toList();
}

/// Filler prose of exactly [n] characters, for full-width lines.
String prose(int n, [int seed = 0]) {
  const words = [
    'audio', 'reader', 'listen', 'page', 'section', 'voice', 'phone', //
    'document', 'chapter', 'speech', 'text', 'resume', 'start', 'play',
  ];
  final b = StringBuffer();
  var i = seed;
  while (b.length < n) {
    if (b.isNotEmpty) b.write(' ');
    b.write(words[i++ % words.length]);
  }
  return b.toString().substring(0, n).trimRight();
}
