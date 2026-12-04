// Facts about sections for the "Start from" card (ST-11 plan 3.4), from the
// map alone: no text is read.
import 'package:shravya_contracts/shravya_contracts.dart';

/// The last page of [section]: the page of the last spoken block before the
/// next section at the same or a higher level starts, or the last page of
/// the document when no such section follows. Only the next section's first
/// page is read, to see whether spoken text comes before its start there
/// (a running header doesn't count).
Future<int> sectionEndPage(
  Manifest map,
  ChunkSource text,
  Section section,
) async {
  final next = nextSection(map, section);
  if (next == null) return map.totals.pages;
  final startIndex = indexOfBlockId(next.startBlock) ?? 1;
  var spokenBefore = false;
  if (startIndex > 1) {
    for (final b in await text.blocksForPage(next.startPage)) {
      if ((indexOfBlockId(b.id) ?? 0) >= startIndex) break;
      if (b.role == BlockRole.body) spokenBefore = true;
    }
  }
  final end = spokenBefore ? next.startPage : next.startPage - 1;
  return end < section.startPage ? section.startPage : end;
}

/// The next section at the same or a higher level than [section] (its
/// sub-sections are inside it), or null.
Section? nextSection(Manifest map, Section section) {
  final sections = map.sections;
  final at = sections.indexWhere((s) => s.id == section.id);
  for (var i = at + 1; at >= 0 && i < sections.length; i++) {
    if (sections[i].level <= section.level) return sections[i];
  }
  return null;
}

/// The section that holds [page]: the last one starting on or before it.
/// Null before the first section, or when there are none.
Section? sectionAt(Manifest map, int page) {
  Section? found;
  for (final s in map.sections) {
    if (s.startPage > page) break;
    found = s;
  }
  return found;
}

/// The card's short list (spec Q2): up to [rows] sections starting with
/// [chosen] (the first section when null). Near the end, earlier ones fill
/// the list, so it always has [rows] when the document has that many.
List<Section> shortList(Manifest map, String? chosen, {int rows = 5}) {
  final all = map.sections;
  if (all.length <= rows) return all;
  final at = chosen == null ? 0 : all.indexWhere((s) => s.id == chosen);
  final from = (at < 0 ? 0 : at).clamp(0, all.length - rows);
  return all.sublist(from, from + rows);
}
