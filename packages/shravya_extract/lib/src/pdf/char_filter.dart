import 'package:meta/meta.dart';

import 'package:shravya_extract_core/shravya_extract_core.dart';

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

  PdfChar? last;
  for (final c in page.chars) {
    // The character just before this one in content order, kept or not.
    final previous = last;
    last = c;
    if (c.generated) {
      kept.add(c);
      continue;
    }
    if (c.unmapped || isUnmapped(c.code)) {
      unmapped++;
      continue;
    }
    // Invisible text over an image or filled shape is the readable copy of
    // something drawn as artwork: an OCR layer on a scan, or a logo drawn as
    // paths. A listener needs it, so only invisible text over nothing is
    // dropped.
    if (_isInvisible(c) && !_hasBackground(c.box, page.backgrounds)) {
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
    if (_isDuplicate(c, kept, previous)) {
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
///
/// The immediately preceding character is never treated as a duplicate: the
/// letters of a ligature ("ff" in "effort", "ffi" in "office") are reported
/// one after another on the same spot. Fake bold repeats a whole run, so its
/// copy of a letter is always further back.
bool _isDuplicate(PdfChar c, List<PdfChar> kept, PdfChar? previous) {
  if (c.isSpace) return false;
  final from = kept.length > 5 ? kept.length - 5 : 0;
  for (var i = kept.length - 1; i >= from; i--) {
    final k = kept[i];
    if (identical(k, previous)) continue;
    if (k.code == c.code && k.box.overlapRatio(c.box) >= 0.9) return true;
  }
  return false;
}
