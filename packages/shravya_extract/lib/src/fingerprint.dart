import 'dart:io';

import 'package:crypto/crypto.dart';

/// SHA-256 of the file's bytes as `sha256:<64 hex>` (ST-01 plan 3.2), read as
/// a stream so large files never sit in memory whole.
Future<String> fingerprintFile(String path) async {
  final digest = await sha256.bind(File(path).openRead()).first;
  return 'sha256:$digest';
}
