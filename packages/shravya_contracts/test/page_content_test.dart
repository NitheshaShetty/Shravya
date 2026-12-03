import 'dart:convert';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// ST-07 A1: the optional page `content` field (contract 1.1).
void main() {
  Map<String, dynamic> pdfSample() =>
      jsonDecode(jsonEncode(validSamples()['pdf-sample']!.manifest))
          as Map<String, dynamic>;

  test('all three values pass the schema', () {
    final m = pdfSample();
    final pages = (m['pages'] as List).cast<Map<String, dynamic>>();
    pages[3]['content'] = 'blank';
    expect(validateStructure(ContractKind.manifest, m), isEmpty);
    pages[3]['content'] = 'pictureOnly';
    expect(validateStructure(ContractKind.manifest, m), isEmpty);
    expect(pages[0]['content'], 'text');
  });

  test('an unknown value fails the schema', () {
    final m = pdfSample();
    ((m['pages'] as List)[3] as Map)['content'] = 'image';
    expect(
      validateStructure(ContractKind.manifest, m).map((e) => e.code),
      contains(ErrorCodes.schemaInvalid),
    );
  });

  test('a 1.0 map without the field still passes', () {
    final m = pdfSample()..['schemaVersion'] = '1.0';
    for (final p in (m['pages'] as List).cast<Map<String, dynamic>>()) {
      p.remove('content');
    }
    expect(validateStructure(ContractKind.manifest, m), isEmpty);
    final model = Manifest.fromJson(m);
    expect(model.pages.every((p) => p.content == null), isTrue);
  });

  test('a page without content leaves the field out of the JSON', () {
    const p = PageInfo(n: 1, label: null, hasText: false, blockCount: 0);
    expect(p.toJson().containsKey('content'), isFalse);
    const q = PageInfo(
      n: 1,
      label: null,
      hasText: true,
      blockCount: 1,
      content: PageContent.pictureOnly,
    );
    expect(q.toJson()['content'], 'pictureOnly');
    expect(PageInfo.fromJson(q.toJson()).content, PageContent.pictureOnly);
  });
}
