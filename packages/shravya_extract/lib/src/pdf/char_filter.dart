import 'package:meta/meta.dart';

import '../text/normalize.dart';
import 'pdfium_reader.dart';

/// Characters kept for layout, and counts of what was dropped (plan 4.3).
@immutable
class FilteredChars {
  const FilteredChars({
    required this.chars,
    required this.invisible,
    required this.whiteOnNothing,
    required this.offPage,
    required this.duplicates,
    required this.unmapped,
  });

  final List<PdfChar> chars;
  final int invisible;
  final int whiteOnNothing;
  final int offPage;
  final int duplicates;

  /// Characters without a usable Unicode mapping (spec 4.3 count).
  final int unmapped;
}

/// Removes text a reader can't see, and duplicates drawn to fake bold
/// (spec 4.2, plan 4.3). Generated spaces and line breaks are kept, because
/// layout uses them as word and line hints.
FilteredChars filterChars(PdfPageText page) {
  final kept = <PdfChar>[];
  var invisible = 0, white = 0, offPage = 0, duplicates = 0, unmapped = 0;

  for (final c in page.chars) {
    if (c.generated) {
      kept.add(c);
      continue;
    }
    if (c.unmapped || isUnmapped(c.code)) {
      unmapped++;
      continue;
    }
    if (_isInvisible(c)) {
      invisible++;
      continue;
    }
    if (!_onPage(c.box, page)) {
      offPage++;
      continue;
    }
    if (_isNearWhite(c) && !_hasBackground(c.box, page.backgrounds)) {
      white++;
      continue;
    }
    if (_isDuplicate(c, kept)) {
      duplicates++;
      continue;
    }
    kept.add(c);
  }

  return FilteredChars(
    chars: kept,
    invisible: invisible,
    whiteOnNothing: white,
    offPage: offPage,
    duplicates: duplicates,
    unmapped: unmapped,
  );
}

/// Render mode 3 (invisible) or 7 (clip only), or a fill-only mode with a
/// fully transparent fill.
bool _isInvisible(PdfChar c) =>
    c.renderMode == RenderMode.invisible ||
    c.renderMode == RenderMode.clip ||
    ((c.renderMode == RenderMode.fill || c.renderMode == RenderMode.fillClip) &&
        c.alpha == 0);

/// The character's centre lies on the visible page.
bool _onPage(Box b, PdfPageText page) =>
    b.centerX >= 0 &&
    b.centerX <= page.width &&
    b.centerY >= 0 &&
    b.centerY <= page.height;

bool _isNearWhite(PdfChar c) => c.red > 240 && c.green > 240 && c.blue > 240;

bool _hasBackground(Box b, List<Box> backgrounds) =>
    backgrounds.any((bg) => bg.containsPoint(b.centerX, b.centerY));

/// The same character drawn again on top of one of the last few kept
/// characters. Some generators fake bold this way.
bool _isDuplicate(PdfChar c, List<PdfChar> kept) {
  if (c.isSpace) return false;
  final from = kept.length > 4 ? kept.length - 4 : 0;
  for (var i = kept.length - 1; i >= from; i--) {
    final k = kept[i];
    if (k.code == c.code && k.box.overlapRatio(c.box) >= 0.9) return true;
  }
  return false;
}
