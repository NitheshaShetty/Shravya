// The scope file (ST-11 task A4).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/start_from/scope_file.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

void main() {
  late Directory tmp;
  late ImportFolder folder;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('scope_');
    folder = ImportFolder(tmp);
  });
  tearDown(() => tmp.delete(recursive: true));

  const kinds = <Scope>[
    StartFromScope(PageTarget(42)),
    StartFromScope(SectionTarget('s3')),
    StartFromScope(BlockTarget('p42-b3')),
    SectionOnlyScope('s3'),
    PageRangeScope(10, 25),
  ];

  for (final scope in kinds) {
    test('${scope.toJson()}: passes the ST-01 schema, reads back', () async {
      await folder.writeScope(scope);
      final json = jsonDecode(folder.scopeFile.readAsStringSync());
      expect(validateStructure(ContractKind.scope, json), isEmpty);
      expect(json, scope.toJson());
      expect((await folder.readScope()).toJson(), scope.toJson());
    });
  }

  test('a second choice replaces the first', () async {
    await folder.writeScope(const PageRangeScope(10, 25));
    await folder.writeScope(const SectionOnlyScope('s1'));
    expect((await folder.readScope()).toJson(), {
      'schemaVersion': '1.0',
      'kind': 'sectionOnly',
      'section': 's1',
    });
  });

  test('start from the beginning removes the file', () async {
    await folder.writeScope(const PageRangeScope(10, 25));
    await folder.clearScope();
    expect(folder.scopeFile.existsSync(), isFalse);
    await folder.clearScope(); // Nothing to remove: fine.
    await folder.writeScope(const PageRangeScope(10, 25));
    await folder.writeScope(const WholeScope());
    expect(folder.scopeFile.existsSync(), isFalse);
  });

  test('missing, broken or wrong files read as the whole document', () async {
    expect(await folder.readScope(), isA<WholeScope>());
    for (final bad in [
      '{',
      '[]',
      '{"schemaVersion":"1.0","kind":"pageRange","startPage":"x"}',
      '{"schemaVersion":"1.0","kind":"teleport"}',
    ]) {
      folder.scopeFile.writeAsStringSync(bad);
      expect(await folder.readScope(), isA<WholeScope>(), reason: bad);
    }
  });
}
