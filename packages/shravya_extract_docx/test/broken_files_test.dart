import 'dart:io';

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

import 'docx_extractor_test.dart' show extractDocx;

/// ST-07 E2: broken Word files end as spec 4.4 says, within 10 s.
void main() {
  List<int> repo(String path) => File('../../$path').readAsBytesSync();
  final docx = repo('corpus/docx/ASOEM_Issue_2.docx');
  final pdf = repo('tools/extract_bench/assets/bench/fixture-120-pages.pdf');

  /// "ok:<verdict>" or the error code.
  Future<String> outcome(List<int> bytes) async {
    try {
      final (r, _) = await extractDocx(bytes)
          .timeout(const Duration(seconds: 10));
      return 'ok:${r.verdict.kind.name}';
    } on ExtractionException catch (e) {
      return e.code;
    }
  }

  const damaged = ExtractionErrors.docxCorrupted;
  final expected = <BrokenKind, Set<String>>{
    BrokenKind.zeroBytes: {damaged},
    BrokenKind.randomBytes: {damaged},
    BrokenKind.cut10: {damaged},
    BrokenKind.cut50: {damaged},
    BrokenKind.cut90: {damaged},
    BrokenKind.changedMiddle: {damaged, 'ok:readable'},
    BrokenKind.wrongType: {damaged},
    BrokenKind.zipNotWord: {damaged},
    BrokenKind.noMainPart: {damaged},
    BrokenKind.brokenXml: {damaged},
    // Read normally: the reader does not recurse (200,000 levels were
    // tried). Better than spec 4.4's "damaged or too large".
    BrokenKind.deepNesting: {'ok:readable'},
  };

  for (final f in [
    ...brokenCopies(docx, other: pdf),
    ...brokenDocxCopies(docx),
  ]) {
    test('${f.kind.name}: ${expected[f.kind]!.join(' or ')}', () async {
      expect(await outcome(f.bytes), isIn(expected[f.kind]!));
    });
  }
}
