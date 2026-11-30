import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';
import 'package:pdfium_dart/pdfium_dart.dart';

/// One character as PDFium reports it, in PDF page coordinates
/// (origin bottom-left, y up).
@immutable
class RawChar {
  const RawChar(this.code, this.left, this.bottom, this.right, this.top);

  /// Unicode code point. 0 when PDFium has no mapping.
  final int code;
  final double left;
  final double bottom;
  final double right;
  final double top;

  @override
  String toString() => String.fromCharCode(code);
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

  /// Every character on page [pageIndex] (0-based), in content-stream order.
  List<RawChar> chars(int pageIndex) {
    _checkOpen();
    final page = _pdfium.FPDF_LoadPage(_doc, pageIndex);
    if (page == nullptr) return const [];
    final text = _pdfium.FPDFText_LoadPage(page);
    final box = malloc<Double>(4);
    try {
      if (text == nullptr) return const [];
      final count = _pdfium.FPDFText_CountChars(text);
      final out = <RawChar>[];
      for (var i = 0; i < count; i++) {
        final code = _pdfium.FPDFText_GetUnicode(text, i);
        _pdfium.FPDFText_GetCharBox(text, i, box, box + 1, box + 2, box + 3);
        out.add(RawChar(code, box[0], box[2], box[1], box[3]));
      }
      return out;
    } finally {
      malloc.free(box);
      if (text != nullptr) _pdfium.FPDFText_ClosePage(text);
      _pdfium.FPDF_ClosePage(page);
    }
  }

  /// Plain text of page [pageIndex], for quick checks.
  String text(int pageIndex) =>
      String.fromCharCodes(chars(pageIndex).map((c) => c.code));

  void close() {
    if (_closed) return;
    _pdfium.FPDF_CloseDocument(_doc);
    _closed = true;
  }

  void _checkOpen() {
    if (_closed) throw StateError('PdfiumReader is closed');
  }
}
