@Tags(['fuzz'])
library;

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:shravya_extract_docx/shravya_extract_docx.dart';
import 'package:test/test.dart';

/// Top-level, so the worker isolate can create the extractor.
Extractor factory() => const DocxExtractor();

/// ST-07 E3: 200 damaged copies, each a success or a known code within
/// 10 s. Not part of a normal run: `dart test -P fuzz`.
void main() {
  test('fuzz: 200 damaged copies', () async {
    final report = await runFuzz(
      factory: factory,
      files: [
        for (final f in [
          'ASOEM_Issue_2.docx',
          'LA_Self_Assessment_Tool.docx',
          'libreoffice-LA_Self_Assessment_Tool.docx',
        ])
          '../../corpus/docx/$f',
      ],
      seed: 701,
    );
    print(report);
    expect(report.failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 30)));
}
