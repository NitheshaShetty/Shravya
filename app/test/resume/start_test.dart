// ST-17 A3: a start with a kept document opens it again: Ready, the
// "Start from" choice and the document's voice.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/start_from/scope_file.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/sample.dart';
import 'kept_document_test.dart' show id, ready;

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late Directory tmp;
  late ImportStore store;
  late ImportFolder folder;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('start_');
    store = ImportStore(tmp);
    folder = await store.create(id);
    await folder.manifest.writeAsString('{}');
    await folder.writeReady(ready());
    await store.keep(id);
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<ProviderContainer> start() async {
    final kept = (await store.load()).open;
    final c = ProviderContainer.test(
      overrides: [
        importStoreProvider.overrideWithValue(store),
        keptDocumentProvider.overrideWithValue(kept),
        previewDocumentProvider.overrideWith((ref) => sampleDoc()),
      ],
    );
    c.listen(previewControllerProvider, (_, _) {});
    await settle();
    return c;
  }

  test('the kept document opens as Ready', () async {
    final c = await start();
    final r = c.read(openDocumentProvider)!.ready;
    expect(r.info.id, id);
    // The import screen only holds an import in progress (ST-18).
    expect(c.read(importControllerProvider), isA<ImportIdle>());
    expect(r.pages, 12);
    expect(c.read(readyImportIdProvider), id);
  });

  test('its "Start from" choice comes back, resolved', () async {
    await folder.writeScope(const SectionOnlyScope('s3'));
    final c = await start();
    final p = c.read(previewControllerProvider);
    expect(p.scope.toJson(), const SectionOnlyScope('s3').toJson());
    expect(p.resolved!.start.block, 'p6-b2');
  });

  test('a choice that no longer fits: the whole document', () async {
    await folder.writeScope(const SectionOnlyScope('gone'));
    final c = await start();
    final p = c.read(previewControllerProvider);
    expect(p.scope, isA<WholeScope>());
    expect(p.resolved, isNull);
  });

  test('its own voice comes back', () async {
    const own = SavedVoice(id: 'v1', locale: 'en-IN', name: 'Aditi');
    await folder.writeVoice(own);
    final c = await start();
    final v = await c.read(ownVoiceProvider.future);
    expect(v?.toJson(), own.toJson());
  });

  test('no kept document: nothing open', () async {
    await store.forget();
    final c = await start();
    expect(c.read(openDocumentProvider), isNull);
    expect(c.read(readyImportIdProvider), isNull);
  });

  test('another document opened later starts with its defaults', () async {
    await folder.writeScope(const SectionOnlyScope('s3'));
    final c = await start();
    final other = ImportReady(
      const ImportInfo(name: 'Other.txt', sizeBytes: 10, id: 'other'),
      1,
      0,
      null,
    );
    c.read(openDocumentProvider.notifier).open(KeptDocument(other));
    await settle();
    expect(c.read(readyImportIdProvider), 'other');
    expect(c.read(previewControllerProvider).resolved, isNull);
  });
}
