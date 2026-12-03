// The import limits (spec 4.4), shared with the extractors so the quick
// checks and reading never disagree (task B2).
import 'package:flutter/foundation.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

abstract final class ImportLimits {
  /// Largest file the app takes: 50 MB (PRD 8.2). Set here only.
  static const int maxBytes = 50 * 1024 * 1024;

  /// Most pages a document may have (ST-02 to ST-04).
  static const int maxPages = 2000;

  /// Longest name shown for pasted text, from its first line (Q4).
  static const int pastedTitleLength = 60;

  /// Options for every extractor. Output is validated against the ST-01
  /// contract in debug builds only (ST-01 plan 4.1).
  static const ExtractionOptions extraction = ExtractionOptions(
    maxBytes: maxBytes,
    maxPages: maxPages,
    validateOutput: kDebugMode,
  );
}
