// Facts about sections for the "Start from" card (ST-11 plan 3.4), from the
// map alone: no text is read.
import 'package:shravya_contracts/shravya_contracts.dart';

/// The last page of [section]: the page of the last block before the next
/// section at the same or a higher level starts, or the last page of the
/// document when no such section follows.
int sectionEndPage(Manifest map, Section section) {
  final sections = map.sections;
  final at = sections.indexWhere((s) => s.id == section.id);
  for (var i = at + 1; at >= 0 && i < sections.length; i++) {
    final next = sections[i];
    if (next.level > section.level) continue; // A sub-section: inside.
    final startsPageTop = indexOfBlockId(next.startBlock) == 1;
    final end = startsPageTop ? next.startPage - 1 : next.startPage;
    return end < section.startPage ? section.startPage : end;
  }
  return map.totals.pages;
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
