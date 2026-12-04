// The start point (ST-10 task B4).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_store.dart';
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
  late Directory tmp;
  late ImportFolder folder;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('start_');
    folder = ImportFolder(tmp);
  });
  tearDown(() => tmp.delete(recursive: true));

  test('start.json passes the ST-01 schema and matches the block', () async {
    final m = map();
    final start = positionAt(
      m,
      block(BlockRole.body),
      now: DateTime.utc(2026, 12, 4, 10, 30, 5, 123),
    );
    await folder.writeStart(start);
    final json = jsonDecode(folder.startFile.readAsStringSync());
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
    expect(await folder.readStart(), start);
  });

  test('a block outside any section', () async {
    final start = positionAt(map(), block(BlockRole.body, section: null));
    await folder.writeStart(start);
    final json = jsonDecode(folder.startFile.readAsStringSync());
    expect(validateStructure(ContractKind.position, json), isEmpty);
    expect(json['section'], isNull);
  });

  test('a second choice replaces the first', () async {
    await folder.writeStart(positionAt(map(), block(BlockRole.body)));
    final second = Position(
      documentId: map().documentId,
      fingerprint: map().fingerprint,
      block: 'p7-b1',
      offset: 0,
      page: 7,
      section: null,
      updatedAt: '2026-12-04T11:00:00Z',
    );
    await folder.writeStart(second);
    expect(await folder.readStart(), second);
  });

  test('no start yet, or a bad file, reads as none', () async {
    expect(await folder.readStart(), isNull);
    folder.startFile.writeAsStringSync('{');
    expect(await folder.readStart(), isNull);
  });

  test('only body blocks can be chosen', () {
    expect(canStartAt(block(BlockRole.body)), isTrue);
    for (final r in BlockRole.values.where((r) => r != BlockRole.body)) {
      expect(canStartAt(block(r)), isFalse, reason: r.name);
    }
  });
}
