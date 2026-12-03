import 'dart:io';

import 'package:pdfium_dart/pdfium_dart.dart';

import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'pdfium_reader.dart';

/// Maps a PDFium open error to a spec 7 code (plan 4.8).
ExtractionException openErrorToException(int pdfiumError) =>
    switch (pdfiumError) {
      FPDF_ERR_PASSWORD => const ExtractionException(
        ExtractionErrors.encrypted,
        'The PDF needs a password.',
      ),
      FPDF_ERR_SECURITY => const ExtractionException(
        ExtractionErrors.unsupported,
        'The PDF uses an unsupported security handler.',
      ),
      // SUCCESS here means the open failed but no reason was kept. On
      // Windows, PDFium reads the error from the OS "last error" value, which
      // the Dart runtime can reset before we ask (seen 2026-12-03, ST-09 A1).
      // The file could not be read, so it counts as damaged.
      FPDF_ERR_SUCCESS ||
      FPDF_ERR_FILE ||
      FPDF_ERR_FORMAT ||
      FPDF_ERR_UNKNOWN => ExtractionException(
        ExtractionErrors.corrupted,
        'PDFium could not read the file (error $pdfiumError).',
      ),
      _ => ExtractionException(
        ExtractionErrors.unsupported,
        'PDFium could not open the file (error $pdfiumError).',
      ),
    };

/// `FPDF_GetFormType` value for a document that is only an XFA form.
const formTypeXfaFull = 2;

/// Opens [path] for extraction, enforcing the size limits and mapping every
/// failure to an [ExtractionException] (spec 7).
///
/// The file size is checked before PDFium touches the file, and the page
/// count straight after opening.
PdfiumReader openForExtraction(String path, ExtractionOptions options) {
  final file = File(path);
  if (!file.existsSync()) {
    throw ExtractionException(
      ExtractionErrors.corrupted,
      'File not found: $path',
    );
  }
  final size = file.lengthSync();
  if (size > options.maxBytes) {
    throw ExtractionException(
      ExtractionErrors.tooLarge,
      'File is $size bytes; the limit is ${options.maxBytes}.',
    );
  }
  final PdfiumReader reader;
  try {
    reader = PdfiumReader.open(path);
  } on PdfOpenException catch (e) {
    throw openErrorToException(e.pdfiumError);
  }
  try {
    final pages = reader.pageCount;
    if (pages > options.maxPages) {
      throw ExtractionException(
        ExtractionErrors.tooLarge,
        'The PDF has $pages pages; the limit is ${options.maxPages}.',
      );
    }
    if (pages < 1) {
      throw const ExtractionException(
        ExtractionErrors.corrupted,
        'The PDF has no pages.',
      );
    }
    if (reader.formType == formTypeXfaFull) {
      throw const ExtractionException(
        ExtractionErrors.unsupported,
        'The PDF is an XFA-only form, which has no static text to read.',
      );
    }
    return reader;
  } catch (_) {
    reader.close();
    rethrow;
  }
}
