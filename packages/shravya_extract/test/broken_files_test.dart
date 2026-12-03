import 'dart:io';

import 'package:shravya_extract/shravya_extract.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

/// ST-07 E2: broken PDFs end as spec 4.4 says, within 10 s. (The open- and
/// owner-password cases are in pdf_extractor_test.dart.)
void main() {
  List<int> repo(String path) => File('../../$path').readAsBytesSync();
  final pdf = repo('tools/extract_bench/assets/bench/fixture-120-pages.pdf');
  final docx = repo('corpus/docx/ASOEM_Issue_2.docx');

  late Directory tmp;
  setUpAll(() async => tmp = await Directory.systemTemp.createTemp('broken'));
  tearDownAll(() => tmp.delete(recursive: true));

  /// "ok:<verdict>" or the error code.
  Future<String> outcome(BrokenFile f) async {
    final path = '${tmp.path}/${f.kind.name}.pdf';
    await File(path).writeAsBytes(f.bytes);
    try {
      final r = await const PdfExtractor()
          .extract(
            ExtractionInput(
              path: path,
              fileName: '${f.kind.name}.pdf',
              documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
            ),
            RecordingSink(),
            options: const ExtractionOptions(validateOutput: true),
          )
          .timeout(const Duration(seconds: 10));
      return 'ok:${r.verdict.kind.name}';
    } on ExtractionException catch (e) {
      return e.code;
    }
  }

  const damaged = ExtractionErrors.corrupted;
  // PDFium often rebuilds a cut or changed file and reads the pages that
  // survived; if none of them hold text, the verdict is empty.
  const recovered = {damaged, 'ok:readable', 'ok:empty'};
  final expected = <BrokenKind, Set<String>>{
    BrokenKind.zeroBytes: {damaged},
    BrokenKind.randomBytes: {damaged},
    BrokenKind.cut10: recovered,
    BrokenKind.cut50: recovered,
    BrokenKind.cut90: recovered,
    BrokenKind.changedMiddle: recovered,
    BrokenKind.wrongType: {damaged},
  };

  for (final f in brokenCopies(pdf, other: docx)) {
    test('${f.kind.name}: ${expected[f.kind]!.join(' or ')}', () async {
      final got = await outcome(f);
      printOnFailure('outcome: $got');
      expect(got, isIn(expected[f.kind]!));
    });
  }

  test(
    'a page PDFium cannot load is skipped (fuzz seed 703 copy 84)',
    () async {
      // Found by the ST-07 E4 fuzz check: 2 KB cut out of the BART paper
      // breaks page 8, and the whole file ended as extract.internal.
      final bart = repo('corpus/pdf/acl-2020-main-703-bart.pdf');
      final got = await outcome(
        BrokenFile(BrokenKind.cut50, fuzzCopy(bart, seed: 703, copy: 84)),
      );
      expect(got, 'ok:readable');
    },
  );
}
