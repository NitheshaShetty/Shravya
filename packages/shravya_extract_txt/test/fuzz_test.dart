@Tags(['fuzz'])
library;

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';
import 'package:test/test.dart';

/// Top-level, so the worker isolate can create the extractor.
Extractor factory() => const TxtExtractor();

/// ST-07 E3: 200 damaged copies, each a success or a known code within
/// 10 s. Not part of a normal run: `dart test -P fuzz`.
void main() {
  test('fuzz: 200 damaged copies', () async {
    final report = await runFuzz(
      factory: factory,
      files: [
        for (final f in [
          'pg1952.txt',
          'utf16le-bom-pg1952.txt',
          'hi-premchand-idgah.txt',
        ])
          '../../corpus/txt/$f',
      ],
      seed: 702,
    );
    print(report);
    expect(report.failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 30)));
}
