// The chosen scope, kept as `scope.json` in the import folder (ST-11 spec
// Q3, plan 3.1). ST-18 keeps the folder, so the scope comes along.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_store.dart';

extension ScopeFile on ImportFolder {
  File get scopeFile => File(p.join(dir.path, 'scope.json'));

  /// Keeps [scope]; a `whole` scope removes the file instead (nothing to
  /// keep: the document plays from the start).
  Future<void> writeScope(Scope scope) async {
    if (scope is WholeScope) return clearScope();
    await scopeFile.writeAsString(jsonEncode(scope.toJson()), flush: true);
  }

  /// "Start from the beginning": removes the kept scope.
  Future<void> clearScope() async {
    if (await scopeFile.exists()) await scopeFile.delete();
  }

  /// The kept scope; `whole` when none was chosen or the file is bad.
  Future<Scope> readScope() async {
    try {
      final json = jsonDecode(await scopeFile.readAsString());
      if (validateStructure(ContractKind.scope, json).isNotEmpty) {
        return const WholeScope();
      }
      return Scope.fromJson(json as Map<String, dynamic>);
    } on Object {
      return const WholeScope();
    }
  }
}
