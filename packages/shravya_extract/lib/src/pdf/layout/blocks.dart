import 'package:shravya_contracts/shravya_contracts.dart';

import 'columns.dart';
import 'model.dart';

/// Bullets and numbered or lettered list markers at the start of a line.
final listMarker = RegExp(
  r'^([•◦▪‣⁃·*\-–—]\s|'
  r'\(?\d{1,3}[.)]\s|\(?[a-zA-Z][.)]\s|\(?[ivxlcdm]{1,6}[.)]\s)',
);

final _endsSentence = RegExp(r'[.!?:]["”’)\]]?$');

/// Body text statistics for a page: what "normal" text looks like.
class BodyStyle {
  const BodyStyle(this.fontSize, this.fontWeight);
  final double fontSize;
  final int fontWeight;

  /// Most common size and weight, weighted by text length.
  factory BodyStyle.of(List<Segment> segments) {
    final sizes = <double>[];
    final weights = <int, int>{};
    for (final s in segments) {
      for (final w in s.words) {
        for (var i = 0; i < w.text.length; i++) {
          sizes.add(w.fontSize);
        }
        weights[w.fontWeight] = (weights[w.fontWeight] ?? 0) + w.text.length;
      }
    }
    final weight = weights.isEmpty
        ? 400
        : weights.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return BodyStyle(median(sizes), weight);
  }
}

/// A short line that is bold or larger than body text (plan 4.4).
bool isHeadingLike(Segment s, BodyStyle body) {
  if (s.isTableRow || s.words.length > 15) return false;
  final larger = s.fontSize >= 1.15 * body.fontSize;
  final bolder = s.fontWeight >= 600 && body.fontWeight < 600;
  return larger || bolder;
}

/// Groups ordered segments into blocks (plan 4.4, D4).
///
/// A new block starts when any of these holds:
/// - the group (column or region) changes;
/// - the line is a table row, a list item, or heading-like (or the previous
///   line was heading-like and this one is not);
/// - the font size changes by more than 15%;
/// - the baseline distance is over 1.6 x font size, or goes upwards;
/// - the line is indented by more than 1 x font size relative to the previous
///   line (except inside a list item, whose wrapped lines are indented);
/// - the previous line ended a sentence and stopped well short of the
///   column's right edge (the last line of a paragraph).
List<LayoutBlock> segmentsToBlocks(
  List<OrderedSegment> ordered,
  BodyStyle body,
) {
  final groupRight = <int, double>{};
  for (final o in ordered) {
    final r = o.segment.box.right;
    if (r > (groupRight[o.group] ?? double.negativeInfinity)) {
      groupRight[o.group] = r;
    }
  }

  final blocks = <LayoutBlock>[];
  var lines = <Segment>[];
  var kind = BlockKind.paragraph;
  var heading = false;
  var group = -1;

  void flush() {
    if (lines.isNotEmpty) {
      blocks.add(LayoutBlock(lines, kind: kind, headingLike: heading));
    }
    lines = <Segment>[];
  }

  for (final o in ordered) {
    final s = o.segment;
    if (s.isTableRow) {
      flush();
      blocks.add(
        LayoutBlock([s], kind: BlockKind.paragraph, headingLike: false),
      );
      group = o.group;
      continue;
    }
    final isHeading = isHeadingLike(s, body);
    final isListStart = listMarker.hasMatch(s.text);

    var start = lines.isEmpty || o.group != group;
    if (!start) {
      final prev = lines.last;
      final fs = prev.fontSize > s.fontSize ? prev.fontSize : s.fontSize;
      final pitch = s.baseline - prev.baseline;
      final sizeChange =
          (s.fontSize - prev.fontSize).abs() /
          (prev.fontSize > 0 ? prev.fontSize : 1);
      final indented = s.box.left - prev.box.left > 1.0 * fs;
      final prevEndedParagraph =
          _endsSentence.hasMatch(prev.text.trimRight()) &&
          prev.box.right < (groupRight[o.group] ?? prev.box.right) - 2.0 * fs;
      start =
          isListStart ||
          isHeading != heading ||
          sizeChange > 0.15 ||
          pitch > 1.6 * fs ||
          pitch < 0 ||
          (indented && kind != BlockKind.listItem && !heading) ||
          prevEndedParagraph;
    }
    if (start) {
      flush();
      kind = isListStart ? BlockKind.listItem : BlockKind.paragraph;
      heading = isHeading;
    }
    lines.add(s);
    group = o.group;
  }
  flush();
  return blocks;
}
