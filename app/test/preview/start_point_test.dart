// The start point (ST-10 task B4), kept as a scope since ST-11.
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/preview/start_point.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'maps.dart';

Block block(BlockRole role, {String? section = 's2'}) => Block(
  id: 'p42-b3',
  kind: BlockKind.paragraph,
  text: 'Some text.',
  page: 42,
  section: section,
  role: role,
  continues: false,
);

void main() {
  test('the position passes the ST-01 schema and matches the block', () {
    final m = map();
    final start = positionAt(
      m,
      block(BlockRole.body),
      now: DateTime.utc(2026, 12, 4, 10, 30, 5, 123),
    );
    final json = start.toJson();
    expect(validateStructure(ContractKind.position, json), isEmpty);
    expect(json, {
      'schemaVersion': '1.0',
      'documentId': m.documentId,
      'fingerprint': m.fingerprint,
      'block': 'p42-b3',
      'offset': 0,
      'page': 42,
      'section': 's2',
      'timeOffsetMs': null,
      'updatedAt': '2026-12-04T10:30:05Z',
    });
  });

  test('a block outside any section', () {
    final json = positionAt(
      map(),
      block(BlockRole.body, section: null),
    ).toJson();
    expect(validateStructure(ContractKind.position, json), isEmpty);
    expect(json['section'], isNull);
  });

  test('the scope starts from the block, resolved without reading', () {
    final b = block(BlockRole.body);
    final scope = scopeAt(b).toJson();
    expect(validateStructure(ContractKind.scope, scope), isEmpty);
    expect(scope['target'], {'type': 'block', 'block': 'p42-b3'});
    final r = resolvedAt(map(), b);
    expect(r.start.block, 'p42-b3');
    expect(r.start.page, 42);
    expect(r.endBlock, isNull);
    expect(r.skippedPages, isEmpty);
    expect(r.containingSection, 's2');
  });

  test('only body blocks can be chosen', () {
    expect(canStartAt(block(BlockRole.body)), isTrue);
    for (final r in BlockRole.values.where((r) => r != BlockRole.body)) {
      expect(canStartAt(block(r)), isFalse, reason: r.name);
    }
  });
}
