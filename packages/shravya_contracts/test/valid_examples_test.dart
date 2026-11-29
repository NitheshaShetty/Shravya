import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('structural', () {
    for (final s in validSamples().values) {
      test('${s.name} manifest', () {
        expect(validateStructure(ContractKind.manifest, s.manifest), isEmpty);
      });
      test('${s.name} chunks', () {
        for (final c in s.chunks) {
          expect(validateStructure(ContractKind.textChunk, c), isEmpty);
        }
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/positions')) {
      test('position $sample.$name', () {
        expect(validateStructure(ContractKind.position, json), isEmpty);
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/scopes')) {
      test('scope $sample.$name', () {
        expect(validateStructure(ContractKind.scope, json), isEmpty);
      });
    }
  });
}
