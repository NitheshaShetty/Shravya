import 'dart:convert';

import 'package:json_schema/json_schema.dart';

import '../schemas/embedded_schemas.dart';
import 'contract_error.dart';

/// The kinds of contract file that can be validated.
enum ContractKind {
  manifest('document-manifest.schema.json'),
  textChunk('text-chunk.schema.json'),
  position('position.schema.json'),
  scope('scope.schema.json');

  const ContractKind(this.schemaFile);

  /// File name under contracts/schemas/.
  final String schemaFile;
}

final _versionPattern = RegExp(r'^(\d+)\.(\d+)$');
final _cache = <ContractKind, JsonSchema>{};

Map<String, dynamic>? _provideRef(String ref) {
  final uri = Uri.parse(ref);
  final name = uri.pathSegments.isEmpty ? ref : uri.pathSegments.last;
  final text = embeddedSchemas[name];
  return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
}

/// Loads (and caches) the compiled schema for [kind].
JsonSchema schemaFor(ContractKind kind) => _cache.putIfAbsent(
  kind,
  () => JsonSchema.create(
    embeddedSchemas[kind.schemaFile]!,
    schemaVersion: SchemaVersion.draft2020_12,
    refProvider: RefProvider.sync(_provideRef),
  ),
);

/// Checks shape, types, enums and ID patterns of [json] against the schema for
/// [kind]. Returns an empty list when valid.
///
/// A `schemaVersion` with an unknown major version gives a single
/// [ErrorCodes.versionUnsupportedMajor] error and stops (spec section 7).
List<ContractError> validateStructure(ContractKind kind, Object? json) {
  if (json is Map) {
    final version = json['schemaVersion'];
    if (version is String) {
      final m = _versionPattern.firstMatch(version);
      if (m != null && m.group(1) != '1') {
        return [
          ContractError(
            ErrorCodes.versionUnsupportedMajor,
            'schemaVersion',
            'Schema version $version is not supported. This reader knows major version 1.',
          ),
        ];
      }
    }
  }
  final result = schemaFor(kind).validate(json);
  return [
    for (final e in result.errors)
      ContractError(
        ErrorCodes.schemaInvalid,
        _toPath(e.instancePath),
        e.message,
      ),
  ];
}

/// Converts a JSON Pointer such as `/pages/3/n` to `pages[3].n`.
String _toPath(String pointer) {
  if (pointer.isEmpty || pointer == '#') return '';
  final parts = pointer.replaceFirst(RegExp(r'^#?/'), '').split('/');
  final out = StringBuffer();
  for (final p in parts) {
    if (int.tryParse(p) != null) {
      out.write('[$p]');
    } else {
      if (out.isNotEmpty) out.write('.');
      out.write(p);
    }
  }
  return out.toString();
}
