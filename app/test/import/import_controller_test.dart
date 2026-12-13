// The import flow with the fake picker and reader (task E3, plan 4.3).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/document_picker.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'fakes.dart';
import 'files.dart';

void main() {
  late ImportStore store;
  late FakePicker picker;
  late FakeReader reader;
  late ProviderContainer c;
  late Directory picks;

  setUp(() {
    store = ImportStore(Directory(p.join(tempDir().path, 'imports')));
    picker = FakePicker();
    reader = FakeReader();
    picks = tempDir();
    c = ProviderContainer.test(
      overrides: [
        importStoreProvider.overrideWithValue(store),
        documentPickerProvider.overrideWithValue(picker),
        documentReaderProvider.overrideWithValue(reader),
      ],
    );
  });

  ImportController ctrl() => c.read(importControllerProvider.notifier);
  ImportState state() => c.read(importControllerProvider);
  List<String> folders() => store.root.existsSync()
      ? [
          for (final d in store.root.listSync())
            if (d is Directory) p.basename(d.path),
        ]
      : [];

  /// Picks a copy of [from] named [name].
  Future<ImportChecked> pick(
    String from, {
    String name = 'Book.txt',
    bool temporary = false,
  }) async {
    picker.picks.add(
      PickedFile(name, copyAs(picks, from, 'p-$name'), temporary: temporary),
    );
    await ctrl().pickFile();
    return state() as ImportChecked;
  }

  test('closing the picker changes nothing', () async {
    await ctrl().pickFile();
    expect(picker.calls, 1);
    expect(state(), isA<ImportIdle>());
    expect(folders(), isEmpty);
  });

  test('a good file is checked and copied; the original stays', () async {
    final s = await pick(corpusTxt);
    expect(s.problem, isNull);
    expect(s.info.name, 'Book.txt');
    expect(s.info.type, DocType.txt);
    expect(s.info.sizeBytes, File(corpusTxt).lengthSync());
    expect(folders(), [s.info.id]);
    expect(store.folder(s.info.id!).source('txt').existsSync(), isTrue);
    expect(File(p.join(picks.path, 'p-Book.txt')).existsSync(), isTrue);
  });

  test("the picker's own copy is moved in", () async {
    final s = await pick(corpusTxt, temporary: true);
    expect(store.folder(s.info.id!).source('txt').existsSync(), isTrue);
    expect(File(p.join(picks.path, 'p-Book.txt')).existsSync(), isFalse);
  });

  test(
    'a refused file is not copied, and the picked copy is deleted',
    () async {
      final png = write(picks, 'x.png', pngHead);
      picker.picks.add(PickedFile('Photo.pdf', png, temporary: true));
      await ctrl().pickFile();
      final s = state() as ImportChecked;
      expect(s.problem, ImportMessages.notSupported);
      expect(s.info.id, isNull);
      expect(folders(), isEmpty);
      expect(File(png).existsSync(), isFalse);
    },
  );

  test('a file that is gone gives cantOpen', () async {
    picker.picks.add(PickedFile('Gone.pdf', p.join(picks.path, 'none.pdf')));
    await ctrl().pickFile();
    expect((state() as ImportChecked).problem, ImportMessages.cantOpen);
  });

  test('Remove goes back and deletes the copy', () async {
    await pick(corpusTxt);
    await ctrl().remove();
    expect(state(), isA<ImportIdle>());
    expect(folders(), isEmpty);
  });

  test('Continue reads to Ready, with progress on the way', () async {
    final s = await pick(corpusTxt);
    final seen = <ImportState>[];
    c.listen(importControllerProvider, (_, n) => seen.add(n));
    reader.next = const FakeRead(pages: 3);
    await ctrl().read();
    final ready = state() as ImportReady;
    expect(ready.info.id, s.info.id);
    expect(ready.pages, 3);
    expect(ready.note, isNull);
    // ST-10 B1: the fake writes "Page N." on each page: 2 spoken words.
    expect(ready.spokenWords, 6);
    final reading = seen.whereType<ImportReading>().toList();
    expect(reading.first.page, 0);
    expect(reading.last.page, 3);
    expect(reading.last.pageCount, 3);
    final folder = store.folder(s.info.id!);
    expect(folder.manifest.existsSync(), isTrue);
    expect(reader.reads.single.$1, DocType.txt);
    expect(reader.reads.single.$2.fileName, 'Book.txt');
    expect(reader.reads.single.$2.path, folder.source('txt').path);
  });

  test('Continue does nothing for a refused file', () async {
    picker.picks.add(PickedFile('x.png', write(picks, 'x.png', pngHead)));
    await ctrl().pickFile();
    await ctrl().read();
    expect(reader.reads, isEmpty);
  });

  test('Cancel gives Cancelled, deletes the output, keeps the copy', () async {
    final s = await pick(corpusTxt);
    reader.next = const FakeRead(pages: 400, delayMs: 5);
    final reading = ctrl().read();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(state(), isA<ImportReading>());
    await ctrl().cancel();
    expect(state(), isA<ImportCancelled>());
    await reading;
    final after = state() as ImportCancelled;
    expect(after.info.id, s.info.id);
    final folder = store.folder(s.info.id!);
    expect(folder.chunks.existsSync(), isFalse);
    expect(folder.manifest.existsSync(), isFalse);
    expect(folder.source('txt').existsSync(), isTrue);
  });

  group('ST-20 A2: Read again and Try again', () {
    Future<ImportCancelled> cancelled() async {
      await pick(corpusTxt);
      reader.next = const FakeRead(pages: 400, delayMs: 5);
      final reading = ctrl().read();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await ctrl().cancel();
      await reading;
      return state() as ImportCancelled;
    }

    test('Read again reads the kept copy to Ready', () async {
      final s = await cancelled();
      reader.next = const FakeRead(pages: 3);
      await ctrl().readAgain();
      final ready = state() as ImportReady;
      expect(ready.info.id, s.info.id);
      expect(ready.pages, 3);
      expect(reader.reads, hasLength(2));
      expect(picker.calls, 1);
      expect(c.read(libraryProvider).map((i) => i.id), [s.info.id]);
    });

    test('Read again straight after Cancel waits for the old read', () async {
      final s = await pick(corpusTxt);
      reader.next = const FakeRead(pages: 400, delayMs: 5);
      final first = ctrl().read();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await ctrl().cancel();
      reader.next = const FakeRead(pages: 3);
      await ctrl().readAgain(); // The old read is still stopping.
      await first;
      final ready = state() as ImportReady;
      expect(ready.pages, 3);
      final folder = store.folder(s.info.id!);
      expect(folder.manifest.existsSync(), isTrue);
      expect(folder.chunks.listSync(), isNotEmpty);
    });

    test('Remove after Cancel deletes the folder', () async {
      await cancelled();
      await ctrl().remove();
      expect(state(), isA<ImportIdle>());
      expect(folders(), isEmpty);
    });

    test('a new pick after Cancel deletes the old copy', () async {
      final s = await cancelled();
      final next = await pick(corpusPdf, name: 'Paper.pdf');
      expect(folders(), [next.info.id]);
      expect(folders(), isNot(contains(s.info.id)));
    });

    test('Try again after "Something went wrong" reads to Ready', () async {
      final s = await pick(corpusTxt);
      reader.next = const FakeRead(pages: 30, error: ExtractionErrors.internal);
      await ctrl().read();
      final pr = state() as ImportProblem;
      expect(pr.canTryAgain, isTrue);
      expect(store.folder(s.info.id!).chunks.existsSync(), isFalse);
      reader.next = const FakeRead(pages: 4);
      await ctrl().tryAgain();
      final ready = state() as ImportReady;
      expect(ready.info.id, s.info.id);
      expect(ready.pages, 4);
      expect(picker.calls, 1);
    });

    test('Try again with the copy gone: "Can\'t open this file"', () async {
      final s = await pick(corpusTxt);
      reader.next = const FakeRead(pages: 30, error: ExtractionErrors.internal);
      await ctrl().read();
      store.folder(s.info.id!).source('txt').deleteSync();
      await ctrl().tryAgain();
      final after = state() as ImportChecked;
      expect(after.problem, ImportMessages.cantOpen);
      expect(after.info.id, isNull);
      expect(after.info.name, 'Book.txt');
      expect(folders(), isEmpty);
      expect(reader.reads, hasLength(1));
    });

    test('no Try again for a locked file', () async {
      await pick(corpusTxt);
      reader.next = const FakeRead(error: ExtractionErrors.encrypted);
      await ctrl().read();
      final pr = state() as ImportProblem;
      expect(pr.canTryAgain, isFalse);
      await ctrl().tryAgain();
      expect(state(), same(pr));
      expect(reader.reads, hasLength(1));
    });

    test('Cancel as reading ends leaves no half document', () async {
      // Cancel at many moments; each run ends either Ready and listed, or
      // Cancelled and not listed (spec 5).
      for (var wait = 0; wait <= 40; wait += 4) {
        await pick(corpusTxt);
        reader.next = const FakeRead(pages: 4, delayMs: 3);
        final before = c.read(libraryProvider).length;
        final reading = ctrl().read();
        await Future<void>.delayed(Duration(milliseconds: wait));
        await ctrl().cancel();
        await reading;
        final listed = c.read(libraryProvider).length - before;
        switch (state()) {
          case ImportReady():
            expect(listed, 1, reason: 'wait $wait');
          case ImportCancelled(:final info):
            expect(listed, 0, reason: 'wait $wait');
            await ctrl().remove();
            expect(folders(), isNot(contains(info.id)));
          case final other:
            fail('wait $wait: $other');
        }
      }
    });
  });

  test('an error shows its ST-07 message, output deleted', () async {
    final s = await pick(corpusTxt);
    reader.next = const FakeRead(pages: 30, error: ExtractionErrors.encrypted);
    await ctrl().read();
    final pr = state() as ImportProblem;
    expect(pr.message, ImportMessage.error(ExtractionErrors.encrypted));
    expect(pr.textPages, 0);
    expect(store.folder(s.info.id!).chunks.existsSync(), isFalse);
  });

  test('some picture pages: Ready, with the ST-07 line', () async {
    await pick(corpusTxt);
    const v = ExtractionVerdict(
      VerdictKind.readable,
      pictureOnlyPages: [4, 9],
      textPages: 8,
    );
    reader.next = const FakeRead(pages: 10, verdict: v);
    await ctrl().read();
    final r = state() as ImportReady;
    expect(r.note, ImportMessage.verdict(v));
  });

  for (final kind in [VerdictKind.empty, VerdictKind.unreadableText]) {
    test('${kind.name}: the problem, no listen choice', () async {
      await pick(corpusTxt);
      final v = ExtractionVerdict(kind);
      reader.next = FakeRead(verdict: v);
      await ctrl().read();
      final pr = state() as ImportProblem;
      expect(pr.message, ImportMessage.verdict(v));
      expect(pr.textPages, 0);
      await ctrl().listenToTextPages();
      expect(state(), same(pr));
    });
  }

  test('scanned with some text: listen to those pages', () async {
    await pick(corpusTxt);
    const v = ExtractionVerdict(VerdictKind.scanned, textPages: 2);
    reader.next = const FakeRead(pages: 12, verdict: v);
    await ctrl().read();
    final pr = state() as ImportProblem;
    expect(pr.message, ImportMessage.verdict(v));
    expect(pr.textPages, 2);
    await ctrl().listenToTextPages();
    expect((state() as ImportReady).pages, 2);
  });

  test('Choose another file drops the old copy', () async {
    final first = await pick(corpusTxt);
    reader.next = const FakeRead(error: ExtractionErrors.docxCorrupted);
    await ctrl().read();
    expect(state(), isA<ImportProblem>());
    final second = await pick(corpusPdf, name: 'Paper.pdf');
    expect(second.info.type, DocType.pdf);
    expect(folders(), [second.info.id]);
    expect(folders(), isNot(contains(first.info.id)));
  });

  test('Choose another file, picker closed: the problem stays', () async {
    final first = await pick(corpusTxt);
    reader.next = const FakeRead(error: ExtractionErrors.docxCorrupted);
    await ctrl().read();
    final pr = state();
    await ctrl().pickFile();
    expect(state(), same(pr));
    expect(folders(), [first.info.id]);
  });

  test('Back after Ready keeps the document (ST-18)', () async {
    final s = await pick(corpusTxt);
    await ctrl().read();
    await ctrl().remove();
    expect(state(), isA<ImportIdle>());
    expect(folders(), [s.info.id]);
    expect(c.read(openDocumentProvider)?.id, s.info.id);
  });

  test('pasted text is read as text, named from its first line', () async {
    await ctrl().pasteText(
      '\n  Chapter one  \nIt was a fine day.',
      fallbackTitle: 'Pasted text',
    );
    final r = state() as ImportReady;
    expect(r.info.name, 'Chapter one');
    expect(r.info.pasted, isTrue);
    expect(r.info.type, DocType.txt);
    final folder = store.folder(r.info.id!);
    expect(
      folder.source('txt').readAsStringSync(),
      '\n  Chapter one  \nIt was a fine day.',
    );
    final json = jsonDecode(folder.manifest.readAsStringSync()) as Map;
    expect((json['source'] as Map)['format'], 'pasted');
    expect(json['title'], 'Chapter one');
    expect(reader.reads.single.$2.fileName, 'Chapter one.txt');
  });

  test('a new import keeps the Ready one, and opens itself (ST-18)', () async {
    await ctrl().pasteText('One', fallbackTitle: 'Pasted text');
    final first = (state() as ImportReady).info.id;
    expect(c.read(openDocumentProvider)?.id, first);
    await ctrl().pasteText('Two', fallbackTitle: 'Pasted text');
    final second = (state() as ImportReady).info.id;
    expect(folders(), unorderedEquals([first, second]));
    expect(c.read(openDocumentProvider)?.id, second);
    expect(
      c.read(libraryProvider).map((i) => i.id),
      unorderedEquals([first, second]),
    );
  });

  test('a cancelled second import leaves the first open (ST-18)', () async {
    await ctrl().pasteText('One', fallbackTitle: 'Pasted text');
    final first = (state() as ImportReady).info.id;
    await pick(corpusTxt); // Checked, not read yet.
    await ctrl().remove(); // Back.
    expect(folders(), [first]);
    expect(c.read(openDocumentProvider)?.id, first);
  });

  test('the open document starts Idle on the import screen', () async {
    expect(state(), isA<ImportIdle>());
  });

  group('ST-17 A2: Ready keeps the document', () {
    test('Ready writes ready.json and kept.json', () async {
      final s = await pick(corpusTxt);
      reader.next = const FakeRead(pages: 3);
      await ctrl().read();
      expect(await store.keptId(), s.info.id);
      final back = (await store.folder(s.info.id!).readReady())!;
      expect(back.pages, 3);
      expect(back.info.name, 'Book.txt');
      expect(back.spokenWords, 6);
    });

    test('Ready writes item.json (ST-18 B1)', () async {
      final s = await pick(corpusTxt);
      reader.next = const FakeRead(pages: 3);
      await ctrl().read();
      final info = (await store.folder(s.info.id!).readItem())!;
      expect(info.added.difference(DateTime.now()).inMinutes.abs(), 0);
      expect(info.title, isNull);
      expect(info.favourite, isFalse);
    });

    test('Ready with the picture pages note keeps the note', () async {
      await pick(corpusTxt);
      const v = ExtractionVerdict(VerdictKind.readable, pictureOnlyPages: [2]);
      reader.next = const FakeRead(pages: 3, verdict: v);
      await ctrl().read();
      final id = (state() as ImportReady).info.id!;
      expect(
        (await store.folder(id).readReady())!.note,
        ImportMessage.verdict(v),
      );
    });

    test('"Listen to the N pages with text" keeps it too', () async {
      await pick(corpusTxt);
      const v = ExtractionVerdict(VerdictKind.scanned, textPages: 2);
      reader.next = const FakeRead(pages: 12, verdict: v);
      await ctrl().read();
      expect(await store.keptId(), isNull); // A problem is not kept.
      await ctrl().listenToTextPages();
      final id = (state() as ImportReady).info.id!;
      expect(await store.keptId(), id);
      expect((await store.folder(id).readReady())!.pages, 2);
    });

    test('Back keeps it (ST-18)', () async {
      final s = await pick(corpusTxt);
      await ctrl().read();
      await ctrl().remove();
      expect(await store.keptId(), s.info.id);
      expect(folders(), [s.info.id]);
    });

    test('a new import keeps it until the new one is Ready (ST-18)', () async {
      await ctrl().pasteText('One', fallbackTitle: 'Pasted text');
      final first = (state() as ImportReady).info.id;
      expect(await store.keptId(), first);
      final s = await pick(corpusTxt); // Checked, not read yet.
      expect(await store.keptId(), first);
      expect(folders(), contains(first));
      await ctrl().read();
      expect(await store.keptId(), s.info.id);
    });

    test('a refused file or a closed picker leaves it', () async {
      await ctrl().pasteText('One', fallbackTitle: 'Pasted text');
      final first = (state() as ImportReady).info.id;
      await ctrl().pickFile(); // Closed.
      expect(await store.keptId(), first);
    });
  });

  group('pastedTitle', () {
    test('the first line, trimmed', () {
      expect(pastedTitle('  Hello  \r\nworld', 'P'), 'Hello');
    });
    test('blank lines at the start are skipped', () {
      expect(pastedTitle('\n\n  \nHello', 'P'), 'Hello');
    });
    test('60 characters at most, cut after a whole word, with …', () {
      final long = '${'a' * 59} ${'b' * 10}';
      expect(pastedTitle(long, 'P'), '${'a' * 59}…');
      expect(pastedTitle('x' * 80, 'P'), '${'x' * 60}…');
      expect(
        pastedTitle(
          'Habiba Jaffrey, Javed Jaffrey wife, duped of Rs 17 crore on '
              'promise of flats',
          'P',
        ),
        'Habiba Jaffrey, Javed Jaffrey wife, duped of Rs 17 crore on…',
      );
      expect(
        pastedTitle(
          'Habiba Jaffrey, Javed Jaffrey wife, duped of Rs 17 '
              'crore xyzw promise',
          'P',
        ),
        'Habiba Jaffrey, Javed Jaffrey wife, duped of Rs 17 crore…',
      );
      expect(pastedTitle('${'a' * 60} b', 'P'), '${'a' * 60}…');
      expect(pastedTitle('a' * 60, 'P'), 'a' * 60);
    });
    test('the fallback for blank text', () {
      expect(pastedTitle('   \n ', 'Pasted text'), 'Pasted text');
    });
    test('emoji are not cut in half', () {
      final t = pastedTitle('😀' * 70, 'P');
      expect(t, '${'😀' * 60}…');
    });
  });
}
