// One limit for the quick checks and every extractor (task B2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_limits.dart';

void main() {
  test('50 MB and 2,000 pages, passed to the extractors', () {
    expect(ImportLimits.maxBytes, 50 * 1024 * 1024);
    expect(ImportLimits.extraction.maxBytes, ImportLimits.maxBytes);
    expect(ImportLimits.extraction.maxPages, ImportLimits.maxPages);
    expect(ImportLimits.maxPages, 2000);
  });
}
