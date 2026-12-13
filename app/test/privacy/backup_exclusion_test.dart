// The iPhone "do not back up" mark (ST-25 spec 4.3.2, plan 3.6, task B2).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/privacy/backup_exclusion.dart';

const channel = MethodChannel('app.shravya/backup');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> calls;
  late Directory tmp;

  setUp(() {
    calls = [];
    tmp = Directory.systemTemp.createTempSync('backup');
    addTearDown(() => tmp.deleteSync(recursive: true));
  });

  void answer(Object? Function(MethodCall) reply) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return reply(call);
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  test('iPhone: marks the folder by its path', () async {
    answer((_) => null);
    await BackupExclusion(iOS: true).exclude(tmp);
    expect(calls.single.method, 'excludeFromBackup');
    expect(calls.single.arguments, tmp.path);
  });

  test('Android: nothing is called (the backup rules do it)', () async {
    answer((_) => null);
    await BackupExclusion(iOS: false).exclude(tmp);
    expect(calls, isEmpty);
  });

  test('an error from the phone is swallowed', () async {
    answer((_) => throw PlatformException(code: 'backup'));
    await expectLater(BackupExclusion(iOS: true).exclude(tmp), completes);
    expect(calls, hasLength(1));
  });

  test('no native side at all is swallowed too', () async {
    // No handler: MissingPluginException.
    await expectLater(BackupExclusion(iOS: true).exclude(tmp), completes);
  });

  test('the store makes the imports folder and marks it at start', () async {
    answer((_) => null);
    final root = Directory(p.join(tmp.path, 'imports'));
    await ImportStore.prepare(root, BackupExclusion(iOS: true));
    expect(root.existsSync(), isTrue);
    expect(calls.single.arguments, root.path);
    // Again at the next start, when it already exists (spec 5).
    await ImportStore.prepare(root, BackupExclusion(iOS: true));
    expect(calls, hasLength(2));
  });
}
