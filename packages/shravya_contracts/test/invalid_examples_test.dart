import 'dart:convert';
import 'dart:io';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Runs a broken example and returns every error code it produces.
///
/// Structural validation runs first. If it fails, semantic checks are skipped,
/// because they need well-formed models.
Future<List<String>> runCase(Map<String, dynamic> c) async {
  final sample = validSamples()[c['sample']]!;
  final target = c['target'] as String;
  // Deep copies, so patches never leak between cases.
  final manifestJson =
      jsonDecode(jsonEncode(sample.manifest)) as Map<String, dynamic>;
  final chunkJsons = [
    for (final ch in sample.chunks)
      jsonDecode(jsonEncode(ch)) as Map<String, dynamic>,
  ];

  final patch = (c['patch'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  if (target == 'manifest') {
    applyPatch(manifestJson, patch);
  } else if (target.startsWith('chunk:')) {
    applyPatch(chunkJsons[int.parse(target.substring(6)) - 1], patch);
  }

  final structural = <ContractError>[
    ...validateStructure(ContractKind.manifest, manifestJson),
    for (final ch in chunkJsons)
      ...validateStructure(ContractKind.textChunk, ch),
  ];
  if (target == 'position') {
    structural.addAll(validateStructure(ContractKind.position, c['json']));
  } else if (target == 'scope') {
    structural.addAll(validateStructure(ContractKind.scope, c['json']));
  }
  if (structural.isNotEmpty) return [for (final e in structural) e.code];

  final manifest = Manifest.fromJson(manifestJson);
  final chunks = [for (final ch in chunkJsons) TextChunk.fromJson(ch)];
  final List<ContractError> semantic;
  switch (target) {
    case 'position':
      semantic = await validatePosition(
        manifest,
        InMemoryChunkSource(manifest, chunks),
        Position.fromJson(c['json'] as Map<String, dynamic>),
      );
    case 'scope':
      semantic = validateScope(
        manifest,
        Scope.fromJson(c['json'] as Map<String, dynamic>),
      );
    default:
      semantic = validateDocument(manifest, chunks);
  }
  return [for (final e in semantic) e.code];
}

/// Minimal JSON Patch: replace, add and remove.
void applyPatch(Object root, List<Map<String, dynamic>> ops) {
  for (final op in ops) {
    final parts = (op['path'] as String).substring(1).split('/');
    Object parent = root;
    for (final p in parts.take(parts.length - 1)) {
      parent = parent is List ? parent[int.parse(p)] : (parent as Map)[p];
    }
    final key = parts.last;
    switch (op['op']) {
      case 'replace' || 'add':
        if (parent is List) {
          final i = key == '-' ? parent.length : int.parse(key);
          op['op'] == 'add'
              ? parent.insert(i, op['value'])
              : parent[i] = op['value'];
        } else {
          (parent as Map)[key] = op['value'];
        }
      case 'remove':
        parent is List
            ? parent.removeAt(int.parse(key))
            : (parent as Map).remove(key);
      default:
        throw UnsupportedError('patch op ${op['op']}');
    }
  }
}

void main() {
  final expected = (readJson('$invalidDir/expected-errors.json') as Map)
      .cast<String, Map<String, dynamic>>();
  final caseFiles =
      Directory(invalidDir)
          .listSync()
          .whereType<File>()
          .where((f) => !f.path.endsWith('expected-errors.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('every case file is listed in expected-errors.json and vice versa', () {
    final names = {
      for (final f in caseFiles)
        f.uri.pathSegments.last.replaceAll('.json', ''),
    };
    expect(names, expected.keys.toSet());
  });

  test('every semantic error code has at least one invalid case', () {
    final covered = {for (final e in expected.values) e['code']};
    for (final code in ErrorCodes.semantic) {
      expect(covered, contains(code), reason: '$code has no invalid example');
    }
  });

  for (final f in caseFiles) {
    final name = f.uri.pathSegments.last.replaceAll('.json', '');
    test('$name fails with ${expected[name]?['code']}', () async {
      final spec = expected[name]!;
      final code = spec['code'] as String;
      final allowed = {code, ...(spec['alsoAllowed'] as List? ?? [])};
      final codes = await runCase(readJson(f.path) as Map<String, dynamic>);
      expect(codes, contains(code));
      expect(
        codes.where((c) => !allowed.contains(c)),
        isEmpty,
        reason: 'unexpected extra errors: $codes',
      );
    });
  }
}
