import 'package:meta/meta.dart';

import 'model.dart';

/// A segment in reading order, with the group it belongs to. A group is one
/// column of one region, or one full-width segment. Blocks never cross
/// groups.
@immutable
class OrderedSegment {
  const OrderedSegment(this.segment, this.group);
  final Segment segment;
  final int group;
}

/// An empty vertical band between columns, in display x coordinates.
@immutable
class Gutter {
  const Gutter(this.start, this.end);
  final double start;
  final double end;

  @override
  String toString() =>
      'Gutter(${start.toStringAsFixed(1)}-${end.toStringAsFixed(1)})';
}

/// Finds gutters: vertical bands inside the text that are (nearly) empty and
/// have substantial text on both sides (plan 4.4, D3).
///
/// Coverage at each x is the summed height of the segments over it. A band is
/// a gutter when its coverage stays at or below 20% of the highest coverage,
/// it is at least 0.8 x the body font size (and 6 pt) wide, and the
/// text on each side reaches 30% of the highest coverage.
List<Gutter> findGutters(
  List<Segment> segments,
  double pageWidth,
  double bodyFontSize,
) {
  if (segments.length < 4) return const [];
  final width = pageWidth.ceil() + 2;
  final cov = List<double>.filled(width, 0);
  var x0 = width, x1 = 0;
  for (final s in segments) {
    final l = s.box.left.floor().clamp(0, width - 1);
    final r = s.box.right.ceil().clamp(0, width - 1);
    if (l < x0) x0 = l;
    if (r > x1) x1 = r;
    for (var x = l; x < r; x++) {
      cov[x] += s.box.height;
    }
  }
  var maxCov = 0.0;
  for (var x = x0; x < x1; x++) {
    if (cov[x] > maxCov) maxCov = cov[x];
  }
  if (maxCov == 0) return const [];
  // Up to 20%: full-width captions, titles and figures cross a real gutter,
  // and on figure-heavy pages they add more than 10% coverage there.
  final low = 0.20 * maxCov;
  // Three-column layouts (IRS Publication 17) have gutters of only 9 to 12 pt.
  // Narrow bands are safe to accept: gaps between words never line up down
  // the page, so they fail the coverage and both-sides tests below anyway.
  final minWidth = [6.0, 0.8 * bodyFontSize].reduce((a, b) => a > b ? a : b);

  final gutters = <Gutter>[];
  var x = x0;
  while (x < x1) {
    if (cov[x] > low) {
      x++;
      continue;
    }
    final start = x;
    while (x < x1 && cov[x] <= low) {
      x++;
    }
    final end = x;
    if (start == x0 || end >= x1 || end - start < minWidth) continue;
    final leftMax = cov.sublist(x0, start).reduce((a, b) => a > b ? a : b);
    final rightMax = cov.sublist(end, x1).reduce((a, b) => a > b ? a : b);
    if (leftMax >= 0.3 * maxCov && rightMax >= 0.3 * maxCov) {
      gutters.add(Gutter(start.toDouble(), end.toDouble()));
    }
  }
  return gutters;
}

/// Puts segments in reading order (plan 4.4, D3).
///
/// Segments that cross a gutter (titles, full-width figures, page headers)
/// split the page into regions. Regions are read top to bottom; within a
/// region, columns left to right, each column top to bottom. With no
/// gutters, the page is one column read top to bottom.
List<OrderedSegment> readingOrder(
  List<Segment> segments,
  double pageWidth,
  double bodyFontSize, {
  List<Gutter>? gutters,
}) {
  final byTop = [...segments]..sort((a, b) => a.box.top.compareTo(b.box.top));
  final found = gutters ?? findGutters(segments, pageWidth, bodyFontSize);
  if (found.isEmpty) {
    return [for (final s in byTop) OrderedSegment(s, 0)];
  }

  bool spans(Segment s) =>
      found.any((g) => s.box.left < g.start && s.box.right > g.end);
  int columnOf(Segment s) => found.where((g) => g.end <= s.box.centerX).length;

  final out = <OrderedSegment>[];
  var group = 0;
  var region = <Segment>[];

  void emitRegion() {
    final columns = <int, List<Segment>>{};
    for (final s in region) {
      columns.putIfAbsent(columnOf(s), () => []).add(s);
    }
    for (final c in columns.keys.toList()..sort()) {
      for (final s in columns[c]!) {
        out.add(OrderedSegment(s, group));
      }
      group++;
    }
    region = [];
  }

  for (final s in byTop) {
    if (spans(s)) {
      emitRegion();
      out.add(OrderedSegment(s, group++));
    } else {
      region.add(s);
    }
  }
  emitRegion();
  return out;
}
