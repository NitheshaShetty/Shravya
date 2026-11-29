import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

DateTime _clock() => DateTime.utc(2026, 11, 29, 20);

class _Doc {
  _Doc(SampleFiles s)
    : manifest = Manifest.fromJson(s.manifest),
      chunks = [for (final c in s.chunks) TextChunk.fromJson(c)];

  final Manifest manifest;
  final List<TextChunk> chunks;

  ChunkSource get source => InMemoryChunkSource(manifest, chunks);

  Position position(Map<String, dynamic> p) => Position(
    documentId: manifest.documentId,
    fingerprint: p['fingerprint'] as String? ?? manifest.fingerprint,
    block: p['block'] as String,
    offset: p['offset'] as int,
    page: p['page'] as int,
    section: p['section'] as String?,
    updatedAt: '2026-11-29T19:05:00Z',
  );
}

Map<String, Object?> _brief(Position p) => {
  'block': p.block,
  'offset': p.offset,
  'page': p.page,
  'section': p.section,
};

void main() {
  final samples = {
    for (final e in validSamples().entries) e.key: _Doc(e.value),
  };
  final cases = readJson('$examplesDir/resolution-cases.json') as Map;

  group('resolveScope (spec 6.1, 6.2)', () {
    for (final c
        in (cases['scopeCases'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'], () async {
        final doc = samples[c['sample']]!;
        final scope = Scope.fromJson(c['scope'] as Map<String, dynamic>);
        final saved = c['saved'] == null
            ? null
            : doc.position(c['saved'] as Map<String, dynamic>);

        final err = c['expectError'] as Map<String, dynamic>?;
        if (err != null) {
          await expectLater(
            resolveScope(doc.manifest, doc.source, scope, saved: saved),
            throwsA(
              isA<ScopeError>()
                  .having((e) => e.code, 'code', err['code'])
                  .having(
                    (e) => e.message,
                    'message',
                    contains(err['messageContains'] as String),
                  ),
            ),
          );
          return;
        }

        final want = c['expect'] as Map<String, dynamic>;
        final got = await resolveScope(
          doc.manifest,
          doc.source,
          scope,
          saved: saved,
          clock: _clock,
        );
        expect(_brief(got.start), want['start']);
        expect(got.endBlock, want['endBlock']);
        expect(got.skippedPages, want['skippedPages']);
        expect(got.containingSection, want['containingSection']);
        if (want.containsKey('restoredStep')) {
          expect(got.restored?.step, want['restoredStep']);
        }
        // The resolved start is itself a valid position.
        expect(
          await validatePosition(doc.manifest, doc.source, got.start),
          isEmpty,
        );
        expect(
          validateStructure(ContractKind.position, got.start.toJson()),
          isEmpty,
        );
      });
    }
  });

  group('restorePosition (spec 6.3)', () {
    for (final c
        in (cases['restoreCases'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'], () async {
        final doc = samples[c['sample']]!;
        final previous = c['previous'] == null
            ? null
            : samples[c['previous']]!.source;
        final want = c['expect'] as Map<String, dynamic>;
        final got = await restorePosition(
          doc.manifest,
          doc.source,
          doc.position(c['saved'] as Map<String, dynamic>),
          previous: previous,
          clock: _clock,
        );
        expect(_brief(got.position), want['position']);
        expect(got.step, want['step']);
        expect(got.moved, want['moved']);
        expect(got.position.fingerprint, doc.manifest.fingerprint);
      });
    }
  });
}
