@Tags(['fuzz'])
library;

import 'package:shravya_extract/shravya_extract.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

/// Top-level, so the worker isolate can create the extractor.
Extractor factory() => const PdfExtractor();

/// ST-07 E3 and E4: 200 damaged copies, each a success or a known code
/// within 10 s. Not part of a normal run: `dart test -P fuzz` (in CI, the
/// `pdf-linux` workflow, started by hand).
void main() {
  test('fuzz: 200 damaged copies', () async {
    final report = await runFuzz(
      factory: factory,
      files: [
        for (final f in [
          'acl-2020-main-703-bart.pdf',
          'acl-d19-1410-sentence-bert.pdf',
          'hi-wikipedia-taj-mahal.pdf',
        ])
          '../../corpus/pdf/$f',
      ],
      seed: 703,
    );
    print(report);
    expect(report.failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 40)));
}
