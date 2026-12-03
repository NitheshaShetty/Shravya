import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';
import 'package:pdfium_dart/pdfium_dart.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart'
    show OutlineEntry;

/// An axis-aligned box in display coordinates: points, origin at the top-left
/// of the page as a viewer shows it, y growing downwards.
@immutable
class Box {
  const Box(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  bool containsPoint(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  /// Overlap area divided by the smaller box's area (0 to 1).
  double overlapRatio(Box o) {
    final w =
        (right < o.right ? right : o.right) - (left > o.left ? left : o.left);
    final h =
        (bottom < o.bottom ? bottom : o.bottom) - (top > o.top ? top : o.top);
    if (w <= 0 || h <= 0) return 0;
    final a = width * height;
    final b = o.width * o.height;
    final smaller = a < b ? a : b;
    return smaller <= 0 ? 0 : (w * h) / smaller;
  }

  @override
  String toString() =>
      'Box(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, '
      '${right.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)})';
}

/// PDF text render modes (ISO 32000, 9.3.6).
abstract final class RenderMode {
  static const fill = 0;
  static const stroke = 1;
  static const fillStroke = 2;
  static const invisible = 3;
  static const fillClip = 4;
  static const strokeClip = 5;
  static const fillStrokeClip = 6;
  static const clip = 7;
}

/// One character with everything layout and filtering need (plan 4.3).
@immutable
class PdfChar {
  const PdfChar({
    required this.code,
    required this.box,
    this.glyphBox,
    required this.fontSize,
    required this.fontWeight,
    required this.renderMode,
    required this.fill,
    required this.angle,
    required this.generated,
    required this.unmapped,
  });

  /// Unicode code point.
  final int code;

  /// Layout box in display coordinates. For drawn characters this is
  /// PDFium's loose box: the glyph's advance width by the font's full
  /// ascent-to-descent height. Neighbouring letters in a word touch, and
  /// every character on a line shares the same top and bottom, which makes
  /// word gaps and baselines reliable whatever the glyph shape.
  final Box box;

  /// The tight box around the visible glyph, when it differs from [box].
  final Box? glyphBox;

  /// In points. 0 when unknown (for example generated characters).
  final double fontSize;

  /// 100 to 900, or -1 when unknown.
  final int fontWeight;

  /// One of [RenderMode].
  final int renderMode;

  /// Fill colour as 0xAARRGGBB.
  final int fill;

  /// Rotation of the glyph in radians (0 for normal horizontal text).
  final double angle;

  /// True for spaces and line breaks PDFium inserted, not drawn by the PDF.
  final bool generated;

  /// True when PDFium found no usable Unicode mapping.
  final bool unmapped;

  int get alpha => (fill >> 24) & 0xFF;
  int get red => (fill >> 16) & 0xFF;
  int get green => (fill >> 8) & 0xFF;
  int get blue => fill & 0xFF;

  bool get isSpace => code == 0x20 || code == 0x0D || code == 0x0A;

  @override
  String toString() => String.fromCharCode(code);
}

/// Everything read from one page.
@immutable
class PdfPageText {
  const PdfPageText({
    required this.index,
    required this.width,
    required this.height,
    required this.rotation,
    required this.chars,
    required this.backgrounds,
    this.pictures = false,
    this.damaged = false,
  });

  /// 0-based page index.
  final int index;

  /// Displayed size in points, rotation applied.
  final double width;
  final double height;

  /// Page rotation in quarter turns clockwise (0 to 3).
  final int rotation;

  /// In content order, as PDFium reports them.
  final List<PdfChar> chars;

  /// Areas covered by images or non-white filled shapes. White text inside one
  /// is visible; white text elsewhere is not (plan 4.3).
  final List<Box> backgrounds;

  /// True when the page holds a picture: an image object (also inside a
  /// form object, one level deep), or more than [pictureMinPaths] path
  /// objects (a drawing, not just a rule or a border). ST-07 plan 4.3.
  final bool pictures;

  /// True when PDFium could not load the page (a damaged file). The page
  /// is then empty, so the pages that survived can still be read (ST-07
  /// spec 4.4; found by the fuzz check, seed 703 copy 84).
  final bool damaged;

  /// Plain text, for quick checks.
  String get text => String.fromCharCodes(chars.map((c) => c.code));
}

/// More path objects than this on a page count as a picture (ST-07 plan
/// 4.3; a starting value, checked on the corpus).
const pictureMinPaths = 20;

/// Devanagari, Bengali, Gurmukhi, Gujarati, Odia, Tamil, Telugu, Kannada,
/// Malayalam and Sinhala.
bool _isIndic(int code) => code >= 0x0900 && code <= 0x0DFF;

/// The reported font size, unless it disagrees with the loose box height by
/// more than a factor of 2. Some PDFs set the font size to 1 and scale text
/// with the text matrix; PDFium then reports about 1 pt, and every threshold
/// that scales with font size would collapse. The loose box already includes
/// that scaling, so its height (about one em) is used instead.
double plausibleFontSize(double reported, double looseHeight) {
  if (looseHeight <= 0) return reported;
  if (reported <= 0 ||
      reported < 0.5 * looseHeight ||
      reported > 2.0 * looseHeight) {
    return looseHeight;
  }
  return reported;
}

/// Thrown when PDFium can't open a document. [pdfiumError] is the value of
/// `FPDF_GetLastError()`.
class PdfOpenException implements Exception {
  const PdfOpenException(this.pdfiumError);
  final int pdfiumError;

  @override
  String toString() => 'PdfOpenException(pdfium error $pdfiumError)';
}

/// The only place that talks to PDFium through FFI (plan 2, 4.3).
///
/// PDFium is not thread-safe: use one reader at a time, from one isolate.
class PdfiumReader {
  PdfiumReader._(this._pdfium, this._doc);

  static PDFium? _lib;

  /// Loads and initialises PDFium once per isolate.
  static PDFium _load() {
    final lib = _lib;
    if (lib != null) return lib;
    final pdfium = getPdfium();
    pdfium.FPDF_InitLibrary();
    return _lib = pdfium;
  }

  /// Opens the PDF at [path]. Throws [PdfOpenException] when PDFium can't.
  static PdfiumReader open(String path, {String? password}) {
    final pdfium = _load();
    final cPath = path.toNativeUtf8();
    final cPassword = password == null ? nullptr : password.toNativeUtf8();
    try {
      final doc = pdfium.FPDF_LoadDocument(cPath.cast(), cPassword.cast());
      if (doc == nullptr) {
        throw PdfOpenException(pdfium.FPDF_GetLastError());
      }
      return PdfiumReader._(pdfium, doc);
    } finally {
      malloc.free(cPath);
      if (cPassword != nullptr) malloc.free(cPassword);
    }
  }

  final PDFium _pdfium;
  final FPDF_DOCUMENT _doc;
  bool _closed = false;

  int get pageCount => _pdfium.FPDF_GetPageCount(_doc);

  /// `FPDF_GetFormType`: 0 none, 1 AcroForm, 2 XFA full, 3 XFA foreground.
  int get formType => _pdfium.FPDF_GetFormType(_doc);

  /// The printed page label for [pageIndex], or null when the PDF has none.
  String? pageLabel(int pageIndex) {
    _checkOpen();
    final s = _readUtf16(
      (buf, len) => _pdfium.FPDF_GetPageLabel(_doc, pageIndex, buf, len),
    );
    return s == null || s.isEmpty ? null : s;
  }

  /// A document metadata value such as `Title`, or null when missing.
  String? metaText(String tag) {
    _checkOpen();
    final cTag = tag.toNativeUtf8();
    try {
      final s = _readUtf16(
        (buf, len) => _pdfium.FPDF_GetMetaText(_doc, cTag.cast(), buf, len),
      );
      return s == null || s.trim().isEmpty ? null : s.trim();
    } finally {
      malloc.free(cTag);
    }
  }

  /// The outline (bookmarks) to depth [maxDepth], in order (ST-05 plan 4.3).
  /// Each entry's page is its destination's, or its GoTo action's; -1 when
  /// it has none. At most [maxEntries] entries; a bookmark seen twice (a
  /// loop in a broken file) ends that branch.
  List<OutlineEntry> outline({int maxDepth = 3, int maxEntries = 5000}) {
    _checkOpen();
    final p = _pdfium;
    final out = <OutlineEntry>[];
    final seen = <int>{};
    void walk(FPDF_BOOKMARK parent, int depth) {
      var b = p.FPDFBookmark_GetFirstChild(_doc, parent);
      while (b != nullptr && out.length < maxEntries && seen.add(b.address)) {
        final title =
            _readUtf16((buf, len) => p.FPDFBookmark_GetTitle(b, buf, len)) ??
            '';
        var dest = p.FPDFBookmark_GetDest(_doc, b);
        if (dest == nullptr) {
          final action = p.FPDFBookmark_GetAction(b);
          if (action != nullptr) dest = p.FPDFAction_GetDest(_doc, action);
        }
        final page = dest == nullptr
            ? -1
            : p.FPDFDest_GetDestPageIndex(_doc, dest);
        out.add(OutlineEntry(title.trim(), depth, page));
        if (depth < maxDepth) walk(b, depth + 1);
        b = p.FPDFBookmark_GetNextSibling(_doc, b);
      }
    }

    walk(nullptr, 1);
    return out;
  }

  /// Reads page [pageIndex] (0-based): characters with attributes, size,
  /// rotation and background areas. The page is closed before returning.
  PdfPageText page(int pageIndex) {
    _checkOpen();
    final p = _pdfium;
    final page = p.FPDF_LoadPage(_doc, pageIndex);
    if (page == nullptr) {
      return PdfPageText(
        index: pageIndex,
        width: 0,
        height: 0,
        rotation: 0,
        chars: const [],
        backgrounds: const [],
        damaged: true,
      );
    }
    final text = p.FPDFText_LoadPage(page);
    final d = malloc<Double>(4);
    final f = malloc<Float>(4);
    final rgba = malloc<UnsignedInt>(4);
    final loose = malloc<FS_RECTF>();
    final dev = malloc<Int>(2);
    final fillMode = malloc<Int>();
    final stroke = malloc<FPDF_BOOL>();
    try {
      final width = p.FPDF_GetPageWidthF(page);
      final height = p.FPDF_GetPageHeightF(page);
      final rotation = p.FPDFPage_GetRotation(page);
      // Page space to display space, via PDFium's own display matrix, so page
      // rotation and crop box are handled exactly as a viewer does.
      const scale = 64.0;
      final sx = (width * scale).round();
      final sy = (height * scale).round();
      (double, double) toDisplay(double x, double y) {
        p.FPDF_PageToDevice(page, 0, 0, sx, sy, 0, x, y, dev, dev + 1);
        return (dev[0] / scale, dev[1] / scale);
      }

      Box displayBox(double l, double b, double r, double t) {
        final (x1, y1) = toDisplay(l, b);
        final (x2, y2) = toDisplay(r, t);
        return Box(
          x1 < x2 ? x1 : x2,
          y1 < y2 ? y1 : y2,
          x1 > x2 ? x1 : x2,
          y1 > y2 ? y1 : y2,
        );
      }

      final chars = <PdfChar>[];
      if (text != nullptr) {
        final renderModes = <int, int>{};
        final count = p.FPDFText_CountChars(text);
        for (var i = 0; i < count; i++) {
          final code = p.FPDFText_GetUnicode(text, i);
          p.FPDFText_GetCharBox(text, i, d, d + 1, d + 2, d + 3);
          final obj = p.FPDFText_GetTextObject(text, i);
          final mode = obj == nullptr
              ? RenderMode.fill
              : renderModes.putIfAbsent(
                  obj.address,
                  () => p.FPDFTextObj_GetTextRenderMode(obj).value,
                );
          var fill = 0xFF000000;
          if (p.FPDFText_GetFillColor(
                text,
                i,
                rgba,
                rgba + 1,
                rgba + 2,
                rgba + 3,
              ) !=
              0) {
            fill = (rgba[3] << 24) | (rgba[0] << 16) | (rgba[1] << 8) | rgba[2];
          }
          // GetCharBox order: left, right, bottom, top.
          final tight = displayBox(d[0], d[2], d[1], d[3]);
          var box = tight;
          var looseHeight = 0.0;
          if (p.FPDFText_GetLooseCharBox(text, i, loose) != 0) {
            final lb = displayBox(
              loose.ref.left,
              loose.ref.bottom,
              loose.ref.right,
              loose.ref.top,
            );
            // Indic scripts keep the tight box: PDFium spreads the characters
            // of one Devanagari glyph cluster over loose boxes with gaps
            // between them, which splits words.
            if (lb.width > 0 && lb.height > 0 && !_isIndic(code)) box = lb;
            looseHeight = lb.height;
          }
          chars.add(
            PdfChar(
              code: code,
              box: box,
              glyphBox: identical(box, tight) ? null : tight,
              fontSize: plausibleFontSize(
                p.FPDFText_GetFontSize(text, i),
                looseHeight,
              ),
              fontWeight: p.FPDFText_GetFontWeight(text, i),
              renderMode: mode,
              fill: fill,
              angle: p.FPDFText_GetCharAngle(text, i),
              generated: p.FPDFText_IsGenerated(text, i) == 1,
              unmapped: p.FPDFText_HasUnicodeMapError(text, i) == 1,
            ),
          );
        }
      }

      final backgrounds = <Box>[];
      var images = 0, paths = 0;
      final forms = <FPDF_PAGEOBJECT>[];
      final objects = p.FPDFPage_CountObjects(page);
      for (var i = 0; i < objects; i++) {
        final obj = p.FPDFPage_GetObject(page, i);
        final type = p.FPDFPageObj_GetType(obj);
        if (type == FPDF_PAGEOBJ_IMAGE) images++;
        if (type == FPDF_PAGEOBJ_PATH) paths++;
        if (type == FPDF_PAGEOBJ_FORM) forms.add(obj);
        var isBackground = type == FPDF_PAGEOBJ_IMAGE;
        if (type == FPDF_PAGEOBJ_PATH &&
            p.FPDFPath_GetDrawMode(obj, fillMode, stroke) != 0 &&
            fillMode.value != FPDF_FILLMODE_NONE &&
            p.FPDFPageObj_GetFillColor(
                  obj,
                  rgba,
                  rgba + 1,
                  rgba + 2,
                  rgba + 3,
                ) !=
                0) {
          final nearWhite = rgba[0] > 240 && rgba[1] > 240 && rgba[2] > 240;
          isBackground = rgba[3] > 0 && !nearWhite;
        }
        if (isBackground &&
            p.FPDFPageObj_GetBounds(obj, f, f + 1, f + 2, f + 3) != 0) {
          // GetBounds order: left, bottom, right, top.
          backgrounds.add(displayBox(f[0], f[1], f[2], f[3]));
        }
      }

      // Inside form objects, one level deep, only while still undecided.
      for (final form in forms) {
        if (images > 0 || paths > pictureMinPaths) break;
        final inner = p.FPDFFormObj_CountObjects(form);
        for (var k = 0; k < inner; k++) {
          final type = p.FPDFPageObj_GetType(p.FPDFFormObj_GetObject(form, k));
          if (type == FPDF_PAGEOBJ_IMAGE) images++;
          if (type == FPDF_PAGEOBJ_PATH) paths++;
          if (images > 0 || paths > pictureMinPaths) break;
        }
      }

      return PdfPageText(
        index: pageIndex,
        width: width,
        height: height,
        rotation: rotation,
        chars: chars,
        backgrounds: backgrounds,
        pictures: images > 0 || paths > pictureMinPaths,
      );
    } finally {
      malloc
        ..free(loose)
        ..free(d)
        ..free(f)
        ..free(rgba)
        ..free(dev)
        ..free(fillMode)
        ..free(stroke);
      if (text != nullptr) p.FPDFText_ClosePage(text);
      p.FPDF_ClosePage(page);
    }
  }

  /// Plain text of page [pageIndex], for quick checks.
  String text(int pageIndex) => page(pageIndex).text;

  void close() {
    if (_closed) return;
    _pdfium.FPDF_CloseDocument(_doc);
    _closed = true;
  }

  void _checkOpen() {
    if (_closed) throw StateError('PdfiumReader is closed');
  }

  /// Calls a PDFium "fill a UTF-16LE buffer" function twice: once for the
  /// size in bytes (including the 2-byte terminator), once to fill it.
  String? _readUtf16(int Function(Pointer<Void> buf, int len) call) {
    final bytes = call(nullptr, 0);
    if (bytes <= 2) return null;
    final buf = malloc<Uint8>(bytes);
    try {
      call(buf.cast(), bytes);
      final units = Uint16List.view(
        Uint8List.fromList(buf.asTypedList(bytes - 2)).buffer,
      );
      return String.fromCharCodes(units);
    } finally {
      malloc.free(buf);
    }
  }
}
