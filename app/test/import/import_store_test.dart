// The private import folders (task C1, spec 4.7).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_store.dart';

import 'files.dart';

void main() {
  late ImportStore store;
  late Directory picked;

  setUp(() {
    store = ImportStore(Directory(p.join(tempDir().path, 'imports')));
    picked = tempDir();
  });

  test('copy keeps the original', () async {
    final from = write(picked, 'a.pdf', pdfHead);
    final folder = await store.create('id-1');
    final f = await store.bringIn(folder, from, 'pdf');
    expect(f.path, p.join(store.root.path, 'id-1', 'source.pdf'));
    expect(f.readAsBytesSync(), pdfHead);
    expect(File(from).existsSync(), isTrue);
  });

  test('move takes the picker cache copy away', () async {
    final from = write(picked, 'a.txt', textHead);
    final folder = await store.create('id-2');
    final f = await store.bringIn(folder, from, 'txt', move: true);
    expect(f.readAsBytesSync(), textHead);
    expect(File(from).existsSync(), isFalse);
  });

  test('delete removes the whole folder', () async {
    final folder = await store.create('id-3');
    await store.bringIn(folder, write(picked, 'a.pdf', pdfHead), 'pdf');
    await store.delete('id-3');
    expect(folder.dir.existsSync(), isFalse);
    await store.delete('id-3'); // twice is fine
  });

  test('clean-up at start keeps only the current import', () async {
    for (final id in ['old-1', 'old-2', 'keep']) {
      await store.create(id);
    }
    await store.cleanUp(keep: 'keep');
    final left = store.root.listSync().map((e) => p.basename(e.path));
    expect(left, ['keep']);
    await store.cleanUp();
    expect(store.root.listSync(), isEmpty);
  });

  test('clean-up with no folder yet does nothing', () async {
    await store.cleanUp();
    expect(store.root.existsSync(), isFalse);
  });

  test('clearOutput removes map and chunks, keeps the file', () async {
    final folder = await store.create('id-4');
    await store.bringIn(folder, write(picked, 'a.txt', textHead), 'txt');
    await folder.chunks.create();
    File(p.join(folder.chunks.path, '0001.json')).writeAsStringSync('{}');
    await folder.writeManifest({'a': 1});
    await folder.clearOutput();
    expect(folder.chunks.existsSync(), isFalse);
    expect(folder.manifest.existsSync(), isFalse);
    expect(folder.source('txt').existsSync(), isTrue);
  });

  group('no space', () {
    FileSystemException err(int code) =>
        FileSystemException('write', 'x', OSError('full', code));

    test('disk full codes are recognised', () {
      expect(isNoSpace(err(28)), isTrue);
      expect(isNoSpace(err(112)), isTrue);
      expect(isNoSpace(err(39)), isTrue);
      expect(isNoSpace(err(2)), isFalse);
      expect(isNoSpace(const FileSystemException('x')), isFalse);
    });

    test('becomes the noSpace message; other errors pass through', () async {
      await expectLater(
        guardSpace(() async => throw err(28)),
        throwsA(
          isA<ImportFailure>().having(
            (f) => f.message,
            'message',
            ImportMessages.noSpace,
          ),
        ),
      );
      await expectLater(
        guardSpace(() async => throw err(2)),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
