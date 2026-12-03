import 'dart:io';

import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

import 'txt_extractor_test.dart' show extractTxt;

/// ST-07 E2: broken text files end as spec 4.4 says, within 10 s.
void main() {
  List<int> repo(String path) => File('../../$path').readAsBytesSync();
  final txt = repo('corpus/txt/pg46.txt');
  final docx = repo('corpus/docx/ASOEM_Issue_2.docx');

  /// "ok:<verdict>" or the error code.
  Future<String> outcome(List<int> bytes) async {
    try {
      final (r, _) = await extractTxt(bytes)
          .timeout(const Duration(seconds: 10));
      return 'ok:${r.verdict.kind.name}';
    } on ExtractionException catch (e) {
      return e.code;
    }
  }

  const notText = ExtractionErrors.txtUnsupported;
  final expected = <BrokenKind, Set<String>>{
    BrokenKind.zeroBytes: {'ok:empty'},
    BrokenKind.randomBytes: {notText},
    BrokenKind.cut10: {'ok:readable'},
    BrokenKind.cut50: {'ok:readable'},
    BrokenKind.cut90: {'ok:readable'},
    BrokenKind.changedMiddle: {
      'ok:readable',
      notText,
      ExtractionErrors.txtEncoding,
    },
    BrokenKind.wrongType: {notText},
  };

  for (final f in brokenCopies(txt, other: docx)) {
    test('${f.kind.name}: ${expected[f.kind]!.join(' or ')}', () async {
      expect(await outcome(f.bytes), isIn(expected[f.kind]!));
    });
  }
}
