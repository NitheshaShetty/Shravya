// ST-18 B2: the library in memory: opening, renaming, starring, deleting,
// and the place saver keeping the list's place (plan 3.2, 3.4).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/resume/place_saver.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../go_to/go_to_test.dart' show Bench, settle;
import '../preview/sample.dart';

ImportReady readyOf(String id) => ImportReady(
  ImportInfo(name: '$id.pdf', sizeBytes: 10, type: DocType.pdf, id: id),
  12,
  5,
  null,
  300,
);

final added = DateTime.utc(2026, 12, 1);
final now = DateTime.utc(2026, 12, 6, 9);

void main() {
  late Directory tmp;
  late ImportStore store;
  late Bench b;

  Future<LibraryItem> folder(String id) async {
    final f = await store.create(id);
    await f.manifest.writeAsString(jsonEncode({}));
    await f.writeReady(readyOf(id));
    final info = ItemInfo(added: added, pages: 12, pageKind: PageKind.pdf);
    await f.writeItem(info);
    return LibraryItem(ready: readyOf(id), info: info);
  }

  /// The sample (open, as the bench opens it) and "other", both on disk.
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lib_');
    store = ImportStore(tmp);
    final items = [await folder(sampleInfo.id!), await folder('other')];
    await store.keep(sampleInfo.id!);
    b = Bench([
      importStoreProvider.overrideWithValue(store),
      startLibraryProvider.overrideWithValue(items),
      libraryClockProvider.overrideWithValue(() => now),
    ]);
    b.c.listen(placeSaverProvider, (_, _) {}); // As ShravyaApp keeps it.
  });
  tearDown(() async {
    b.c.dispose();
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write may still hold a file.
    }
  });

  /// Real files take real time: waits for [ready] (up to 3 s).
  Future<void> until(Future<bool> Function() ready) async {
    for (var i = 0; i < 150 && !await ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Library lib() => b.c.read(libraryProvider.notifier);
  LibraryItem? item(String id) => lib().item(id);
  String? openId() => b.c.read(openDocumentProvider)?.id;

  group('changes', () {
    test('rename: saved, then shown', () async {
      expect(await lib().rename('other', 'My notes'), isTrue);
      expect(item('other')!.title, 'My notes');
      expect((await store.folder('other').readItem())!.title, 'My notes');
    });

    test('favourite on and off', () async {
      expect(await lib().setFavourite('other', true), isTrue);
      expect(item('other')!.info.favourite, isTrue);
      expect((await store.folder('other').readItem())!.favourite, isTrue);
      await lib().setFavourite('other', false);
      expect(item('other')!.info.favourite, isFalse);
    });

    test('a change that cannot be saved leaves the list as it was', () async {
      await store.folder('other').dir.delete(recursive: true);
      expect(await lib().rename('other', 'Lost'), isFalse);
      expect(item('other')!.title, 'other.pdf');
      expect(await lib().setFavourite('other', true), isFalse);
      expect(item('other')!.info.favourite, isFalse);
    });

    test('an unknown id changes nothing', () async {
      expect(await lib().rename('nope', 'x'), isFalse);
    });
  });

  group('opening', () {
    test('open: the open document, named in kept.json', () async {
      expect(openId(), sampleInfo.id);
      expect(await lib().open('other'), isTrue);
      expect(openId(), 'other');
      expect(await store.keptId(), 'other');
    });

    test('open reads the saved place from its files', () async {
      final place = SavedPlace(
        const Position(
          documentId: 'other',
          fingerprint: 'f',
          block: 'p4-b2',
          offset: 0,
          page: 4,
          section: 's2',
          updatedAt: '2026-12-06T00:00:00Z',
        ),
        const WholeScope(),
      );
      await store.folder('other').writePlace(place);
      await lib().open('other');
      expect(b.c.read(openDocumentProvider)!.place, place);
    });

    test('files gone: false, and nothing changes', () async {
      await store.folder('other').dir.delete(recursive: true);
      expect(await lib().open('other'), isFalse);
      expect(openId(), sampleInfo.id);
    });

    test(
      'opening another while reading stops it and saves its place',
      () async {
        await b.play();
        await b.say(SpeechWord(filler(32), 50, 55));
        expect(b.state.active, isTrue);
        await lib().open('other');
        await settle();
        expect(openId(), 'other');
        expect(b.c.read(readingProvider).active, isFalse);
        final f = store.folder(sampleInfo.id!);
        // Play may save an earlier place first (offset 0); wait for the
        // place saved on stop, not just any place (ST-20 C1: slow on CI).
        await until(() async => (await f.readPlace())?.position.offset == 33);
        await until(
          () async => item(sampleInfo.id!)!.place?.position.offset == 33,
        );
        final saved = await f.readPlace();
        expect((saved!.position.block, saved.position.offset), ('p3-b2', 33));
        // The list's line follows the saved place.
        expect(item(sampleInfo.id!)!.place, saved);
      },
    );

    test('a restart opens the last one opened', () async {
      await lib().open('other');
      expect((await store.load()).open?.id, 'other');
    });
  });

  group('reading on the open document', () {
    test('Play sets "last played"', () async {
      expect(item(sampleInfo.id!)!.info.lastPlayed, isNull);
      await b.play();
      await settle();
      final f = store.folder(sampleInfo.id!);
      await until(() async => (await f.readItem())?.lastPlayed != null);
      expect(item(sampleInfo.id!)!.info.lastPlayed, now);
      expect((await store.folder(sampleInfo.id!).readItem())!.lastPlayed, now);
    });

    test('the list keeps the place the saver writes', () async {
      await b.play();
      await b.ctl.pause();
      await settle();
      await b.c.read(placeSaverProvider)!.idle();
      final saved = await store.folder(sampleInfo.id!).readPlace();
      expect(saved, isNotNull);
      expect(item(sampleInfo.id!)!.place, saved);
    });
  });

  group('delete', () {
    test('another item: its files go', () async {
      await lib().delete('other');
      expect(item('other'), isNull);
      expect(store.folder('other').dir.existsSync(), isFalse);
      expect(openId(), sampleInfo.id);
    });

    test('the open item: reading stops, nothing is open', () async {
      await b.play();
      await lib().delete(sampleInfo.id!);
      await settle();
      expect(openId(), isNull);
      expect(b.c.read(readingProvider).active, isFalse);
      expect(await store.keptId(), isNull);
      expect(store.folder(sampleInfo.id!).dir.existsSync(), isFalse);
      expect((await store.load()).items.map((i) => i.id), ['other']);
    });

    test('item.json and ready.json go first', () async {
      // A file the delete can't remove keeps the folder, but not the item.
      final f = store.folder('other');
      final held = await File('${f.dir.path}/held').open(mode: FileMode.write);
      await lib().delete('other');
      expect(item('other'), isNull);
      expect(f.itemFile.existsSync(), isFalse);
      expect(f.readyFile.existsSync(), isFalse);
      await held.close();
      // The next start removes what is left.
      await store.load();
      expect(f.dir.existsSync(), isFalse);
    });
  });

  test('a new import is listed and opened', () async {
    final c = b.c;
    final f = await store.create('new');
    await f.manifest.writeAsString(jsonEncode({}));
    await c
        .read(libraryProvider.notifier)
        .addAndOpen(
          LibraryItem(
            ready: readyOf('new'),
            info: ItemInfo(added: now, pages: 1, pageKind: PageKind.pdf),
          ),
        );
    expect(item('new'), isNotNull);
    expect(item('new')!.sizeBytes, greaterThan(0));
    expect(openId(), 'new');
    expect(await store.keptId(), 'new');
    // The import controller is not involved: its state stays as it was.
    expect(c.read(importControllerProvider), isA<ImportReady>());
  });
}
