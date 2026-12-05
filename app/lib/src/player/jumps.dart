// Where back and forward 15 seconds and previous and next section land
// (ST-14 spec 4.7, 4.8; plan 3.2, 3.3).
import 'package:shravya_contracts/shravya_contracts.dart';

import 'text_walker.dart';

/// Characters of spoken text one second covers at 1.0x (spec Q1).
const charsPerSecond = 15;

/// How long a skip is, in seconds (spec 4.7).
const skipSeconds = 15;

/// How much of a section must be read before Previous starts it again
/// rather than going to the one before (spec 4.8).
const restartSeconds = 3;

/// Characters for [seconds] of speech at [speed].
int charsFor(num seconds, double speed) =>
    (seconds * charsPerSecond * speed).round();

/// The stop on [p] that holds ([block], [offset]): the last one at or
/// before it, or null when the page has none before it.
Stop? _stopAt(PageStops p, String block, int offset) {
  Stop? found;
  for (final s in p.stops) {
    if (compareAt(s.block, s.offset, block, offset) > 0) break;
    found = s;
  }
  return found;
}

/// Where ([block], [offset]) is in its page's spoken text.
int _charAt(PageStops p, String block, int offset) {
  final s = _stopAt(p, block, offset);
  if (s == null) return 0;
  final into = s.block == block ? offset - s.offset : 0;
  return s.at + (into < 0 ? 0 : into);
}

/// Where [chars] of spoken text before or after ([block], [offset]) lands,
/// as a stop (spec 4.7).
///
/// Back: the start of the sentence that holds that point, at least one
/// sentence back; the start edge when it is passed. Forward: the first stop
/// at or after that point, at least one sentence on; null when that is past
/// the end edge (reading should finish).
Future<Stop?> skipTarget(
  TextWalker walker, {
  required String block,
  required int offset,
  required int chars,
  required bool back,
  ScopeEdges edges = const ScopeEdges(),
}) async {
  final page = pageOfBlockId(block) ?? 1;
  final here = await walker.page(page);
  final cur = _stopAt(here, block, offset);
  return back
      ? _back(walker, here, cur, chars, edges)
      : _forward(walker, here, _charAt(here, block, offset), cur, chars, edges);
}

Future<Stop?> _forward(
  TextWalker walker,
  PageStops here,
  int point,
  Stop? cur,
  int chars,
  ScopeEdges edges,
) async {
  final last = edges.lastPage ?? walker.pageCount;
  var base = -point;
  for (var p = here.page; p <= last; p++) {
    final ps = p == here.page ? here : await walker.page(p);
    for (final s in ps.stops) {
      if (p == here.page &&
          cur != null &&
          compareAt(s.block, s.offset, cur.block, cur.offset) <= 0) {
        continue;
      }
      if (p == here.page && cur == null && s.at < point) continue;
      if (base + s.at < chars) continue;
      return edges.holds(s) ? s : null;
    }
    base += ps.length;
  }
  return null;
}

Future<Stop?> _back(
  TextWalker walker,
  PageStops here,
  Stop? cur,
  int chars,
  ScopeEdges edges,
) async {
  final first = edges.firstPage ?? 1;
  // The sentence being read; with none before the position on this page,
  // count from the page's start.
  final from = cur?.at ?? 0;
  Stop? earliest = cur != null && edges.holds(cur) ? cur : null;
  var base = 0;
  for (var p = here.page; p >= first && p >= 1; p--) {
    final ps = p == here.page ? here : await walker.page(p);
    if (p != here.page) base += ps.length;
    for (final s in ps.stops.reversed) {
      if (p == here.page && s.at >= from) continue;
      if (!edges.holds(s)) return earliest;
      earliest = s;
      final d = p == here.page ? from - s.at : from + base - s.at;
      if (d >= chars) return s;
    }
  }
  return earliest;
}

/// Spoken characters from [from] to ([block], [offset]), stopping once
/// past [cap].
Future<int> charsBetween(
  TextWalker walker,
  Stop from, {
  required String block,
  required int offset,
  required int cap,
}) async {
  final to = pageOfBlockId(block) ?? from.page;
  var total = 0;
  for (var p = from.page; p <= to; p++) {
    final ps = await walker.page(p);
    final start = p == from.page ? from.at : 0;
    final end = p == to ? _charAt(ps, block, offset) : ps.length;
    total += end - start;
    if (total > cap) return total;
  }
  return total;
}

/// Where previous or next section lands (spec 4.8), or null when the
/// button is off. [sections] is the map's list (ST-11's section list).
///
/// Next: the next section in the list. Previous: this section again when
/// more than [restartChars] of it have been read, else the one before.
/// Neither goes past the edges; Previous stops at the start edge.
Future<Stop?> sectionTarget(
  TextWalker walker,
  List<Section> sections, {
  required String block,
  required int offset,
  required bool next,
  required int restartChars,
  ScopeEdges edges = const ScopeEdges(),
}) async {
  if (sections.isEmpty) return null;
  var i = -1;
  for (var k = 0; k < sections.length; k++) {
    if (compareAt(sections[k].startBlock, 0, block, offset) > 0) break;
    i = k;
  }
  if (next) {
    for (var k = i + 1; k < sections.length; k++) {
      final s = await walker.firstStopFrom(
        sections[k].startBlock,
        lastPage: edges.lastPage,
      );
      if (s == null || !edges.holds(s)) return null;
      // A section with no spoken text of its own: try the one after.
      if (k + 1 < sections.length &&
          compareAt(s.block, s.offset, sections[k + 1].startBlock, 0) >= 0) {
        continue;
      }
      return s;
    }
    return null;
  }
  if (i < 0) return null;
  final start = await walker.firstStopFrom(sections[i].startBlock);
  Future<bool> readMoreThan(Stop from) async =>
      await charsBetween(
        walker,
        from,
        block: block,
        offset: offset,
        cap: restartChars,
      ) >
      restartChars;
  Stop? target;
  if (start != null && await readMoreThan(start)) {
    target = start;
  } else if (i > 0) {
    target = await walker.firstStopFrom(sections[i - 1].startBlock);
  }
  if (target != null && edges.holds(target)) return target;
  // Before the start edge: the edge itself, if far enough from it.
  final a = edges.startBlock;
  if (a == null) return null;
  final edge = await walker.firstStopFrom(a);
  if (edge == null || !edges.holds(edge)) return null;
  if (compareAt(edge.block, edge.offset, block, offset) > 0) return null;
  return await readMoreThan(edge) ? edge : null;
}
