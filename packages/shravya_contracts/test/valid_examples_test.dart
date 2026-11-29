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

  group('semantic', () {
    final samples = validSamples();
    for (final s in samples.values) {
      test('${s.name} document', () {
        final m = Manifest.fromJson(s.manifest);
        final chunks = [for (final c in s.chunks) TextChunk.fromJson(c)];
        expect(validateDocument(m, chunks), isEmpty);
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/positions')) {
      test('position $sample.$name', () async {
        final s = samples[sample]!;
        final m = Manifest.fromJson(s.manifest);
        final src = InMemoryChunkSource(m, [
          for (final c in s.chunks) TextChunk.fromJson(c),
        ]);
        expect(
          await validatePosition(m, src, Position.fromJson(json)),
          isEmpty,
        );
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/scopes')) {
      test('scope $sample.$name', () {
        final m = Manifest.fromJson(samples[sample]!.manifest);
        expect(validateScope(m, Scope.fromJson(json)), isEmpty);
      });
    }
  });

  group('models round-trip and still match the schema', () {
    for (final s in validSamples().values) {
      test(s.name, () {
        final m = Manifest.fromJson(s.manifest);
        expect(validateStructure(ContractKind.manifest, m.toJson()), isEmpty);
        for (final c in s.chunks) {
          final chunk = TextChunk.fromJson(c);
          expect(
            validateStructure(ContractKind.textChunk, chunk.toJson()),
            isEmpty,
          );
        }
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/positions')) {
      test('position $sample.$name', () {
        final p = Position.fromJson(json);
        expect(validateStructure(ContractKind.position, p.toJson()), isEmpty);
      });
    }
    for (final (sample, name, json) in prefixedFiles('$validDir/scopes')) {
      test('scope $sample.$name', () {
        final s = Scope.fromJson(json);
        expect(validateStructure(ContractKind.scope, s.toJson()), isEmpty);
        expect(s.toJson(), json);
      });
    }
  });
}
