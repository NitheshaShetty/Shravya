// Headers, footers and page numbers (ST-06 plan 4.2), as pure Dart over the
// block facts ST-05 already collects, so it tests without PDFium. The PDF
// extractor calls [MarginClassifier.classify] with a chunk's pages just
// before the chunk is sent; those pages are still pending then, so nothing
// sent ever changes.
import 'package:shravya_contracts/shravya_contracts.dart';

import 'headings.dart';
import 'text/hyphens.dart';

/// One page for [MarginClassifier.classify]: its 0-based index and blocks.
typedef MarginPage = ({int index, List<StyledBlock> blocks});

/// Decides which margin blocks are headers, footers and page numbers.
class MarginClassifier {
  /// For each margin (true: top) and text key, the pages it was seen on.
  final Map<(bool, String), Set<int>> _seen = {};

  /// The role of each block of [pages] (spec 4.2, 4.3, Q1): every margin key
  /// of these pages is recorded first, so a decision sees the rest of the
  /// chunk ahead and every page before it.
  List<List<BlockRole>> classify(List<MarginPage> pages) {
    for (final p in pages) {
      for (final b in p.blocks) {
        final top = _top(b);
        if (top == null) continue;
        _seen.putIfAbsent((top, marginKey(b.text)), () => {}).add(p.index);
      }
    }
    return [
      for (final p in pages)
        [for (final b in p.blocks) _role(b, p.index, p.blocks)],
    ];
  }

  BlockRole _role(StyledBlock b, int page, List<StyledBlock> onPage) {
    final top = _top(b);
    if (top == null) return BlockRole.body;
    if (isPageNumber(b.text)) {
      // The only lone number in its band; several are footnote markers
      // (seen on USGS: "5", "6", "7" at the foot of a page).
      final lone = onPage
          .where((o) => _top(o) == top && isPageNumber(o.text))
          .length;
      return lone == 1 ? BlockRole.pageNumber : BlockRole.body;
    }
    // A page number joined to a title ("Saving spreadsheets | 103",
    // "103 | Getting Started 7.4", "www.nasa.gov | 3"): a header or footer
    // wherever it is, even when each version covers only a few pages.
    if (_numberedRunning.hasMatch(b.text.trim())) {
      return top ? BlockRole.header : BlockRole.footer;
    }
    final pages = _seen[(top, marginKey(b.text))] ?? const <int>{};
    if (_repeats(pages) ||
        _repeats({
          for (final p in pages)
            if (p.isEven == page.isEven) p,
        }, step: 2)) {
      return top ? BlockRole.header : BlockRole.footer;
    }
    return BlockRole.body;
  }

  /// On at least 3 pages, and on at least half the pages of its stretch
  /// (from its first to its last page). [step] 2 counts only every other
  /// page (alternating left and right pages).
  static bool _repeats(Set<int> pages, {int step = 1}) {
    if (pages.length < 3) return false;
    var first = pages.first, last = pages.first;
    for (final p in pages) {
      if (p < first) first = p;
      if (p > last) last = p;
    }
    final stretch = (last - first) ~/ step + 1;
    return pages.length * 2 >= stretch;
  }

  static bool? _top(StyledBlock b) => marginTop(b);
}

final _numberedRunning = RegExp(
  r'^(?:[0-9]{1,4}\s*[|·•–—]\s*\S.{0,80}|\S.{0,80}\s*[|·•–—]\s*[0-9]{1,4})$',
);

/// The header and footer bands: the top and bottom 12% of the page. Wider
/// than ST-05's 8%, because footers such as "Page 19" sit at about 89% of
/// the page (seen on NIST AI 100-1). Anything flagged must still repeat, or
/// be only a page number.
const marginBand = 0.12;

/// True when [b] is in the top band, false in the bottom band, null in
/// neither (ST-06 plan 4.2).
bool? marginTop(StyledBlock b) {
  if (b.pageHeight <= 0) return null;
  if (b.bottom <= marginBand * b.pageHeight) return true;
  if (b.top >= (1 - marginBand) * b.pageHeight) return false;
  return null;
}

/// Text with case, spaces and punctuation ignored and digits replaced by
/// `#`, so "Page 3" and "Page 4" are the same running text.
String marginKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '')
    .replaceAll(RegExp(r'[0-9०-९]+'), '#');
