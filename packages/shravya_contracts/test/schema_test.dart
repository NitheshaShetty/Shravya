import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_contracts/src/schemas/embedded_schemas.dart';
import 'package:test/test.dart';

const schemasDir = '../../contracts/schemas';

void main() {
  test('every schema compiles under draft 2020-12', () {
    for (final kind in ContractKind.values) {
      expect(() => schemaFor(kind), returnsNormally, reason: kind.schemaFile);
    }
  });

  test(
    'embedded schemas match contracts/schemas (run tool/embed_schemas.dart)',
    () {
      final files = Directory(schemasDir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.schema.json'));
      final onDisk = {
        for (final f in files)
          f.uri.pathSegments.last: f.readAsStringSync().replaceAll(
            '\r\n',
            '\n',
          ),
      };
      expect(embeddedSchemas.keys.toSet(), onDisk.keys.toSet());
      for (final name in onDisk.keys) {
        expect(embeddedSchemas[name], onDisk[name], reason: '$name is stale');
      }
    },
  );

  test('unknown major version is rejected before schema checks', () {
    final errors = validateStructure(ContractKind.scope, {
      'schemaVersion': '2.0',
      'kind': 'whole',
    });
    expect(errors.map((e) => e.code), [ErrorCodes.versionUnsupportedMajor]);
  });

  test('unknown minor version and extra fields are accepted', () {
    final errors = validateStructure(ContractKind.scope, {
      'schemaVersion': '1.7',
      'kind': 'whole',
      'futureField': true,
    });
    expect(errors, isEmpty);
  });

  test(r'cross-file $ref to common definitions is enforced', () {
    final errors = validateStructure(ContractKind.scope, {
      'schemaVersion': '1.0',
      'kind': 'sectionOnly',
      'section': 'chapter-3',
    });
    expect(errors, isNotEmpty);
  });

  test('scope oneOf rejects a pageRange without endPage', () {
    final errors = validateStructure(ContractKind.scope, {
      'schemaVersion': '1.0',
      'kind': 'pageRange',
      'startPage': 3,
    });
    expect(errors, isNotEmpty);
    expect(errors.first.code, ErrorCodes.schemaInvalid);
  });
}
