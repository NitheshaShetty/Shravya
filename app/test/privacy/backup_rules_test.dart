// Imported documents stay out of Android backups (ST-25 spec 4.3.1, plan
// 3.5, task B1). Settings stay in.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const res = 'android/app/src/main/res/xml';

/// The exclude rules in [xml], as "domain:path".
List<String> excludes(String xml) => [
  for (final m in RegExp(
    r'<exclude\s+domain="([^"]+)"\s+path="([^"]+)"\s*/>',
  ).allMatches(xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')))
    '${m.group(1)}:${m.group(2)}',
];

/// The text between `<tag>` and `</tag>`.
String section(String xml, String tag) {
  final m = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(xml);
  expect(m, isNotNull, reason: '<$tag> is missing');
  return m!.group(1)!;
}

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('the manifest names both rule files and keeps backup on', () {
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    // Settings are still backed up.
    expect(manifest, isNot(contains('android:allowBackup="false"')));
  });

  test('Android 12+: imports left out of cloud backup and transfer, only', () {
    final xml = File('$res/data_extraction_rules.xml').readAsStringSync();
    expect(excludes(section(xml, 'cloud-backup')), ['file:imports/']);
    expect(excludes(section(xml, 'device-transfer')), ['file:imports/']);
    expect(xml, isNot(contains('<include')));
  });

  test('Android 11 and earlier: imports left out, only', () {
    final xml = File('$res/backup_rules.xml').readAsStringSync();
    expect(excludes(section(xml, 'full-backup-content')), ['file:imports/']);
    expect(xml, isNot(contains('<include')));
  });

  test('the imports folder is in the files area the rules name', () {
    // path_provider's support folder is Android's files folder
    // (getFilesDir), and the store keeps imports there.
    final store = File('lib/src/import/import_store.dart').readAsStringSync();
    expect(store, contains('getApplicationSupportDirectory'));
    expect(store, contains("p.join(support.path, 'imports')"));
  });
}
