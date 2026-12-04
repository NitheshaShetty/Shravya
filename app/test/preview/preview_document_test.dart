// ChunkCache and PreviewDocument (ST-10 task B3).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'maps.dart';

/// [pages] pages of 20 per chunk; page n has n % 3 blocks ("p{n} b{m}").
List<TextChunk> chunksFor(int pages, {int per = 20}) => [
  for (var c = 1; (c - 1) * per < pages; c++)
    TextChunk(
      schemaVersion: '1.1',
      documentId: '00000000-0000-4000-8000-000000000001',
      chunk: c,
      firstPage: (c - 1) * per + 1,
      lastPage: (c * per).clamp(1, pages),
      blocks: [
        for (var n = (c - 1) * per + 1; n <= (c * per).clamp(1, pages); n++)
          for (var m = 1; m <= n % 3; m++)
            Block(
              id: 'p$n-b$m',
              kind: BlockKind.paragraph,
              text: 'p$n b$m',
              page: n,
              section: null,
              role: BlockRole.body,
              continues: false,
            ),
      ],
    ),
];

Future<void> idle() => Future<void>.delayed(Duration.zero);

void main() {
  test('page to chunk, across chunk edges', () async {
    final doc = PreviewDocument.memory(map(pages: 45), chunksFor(45));
    expect(doc.chunkOf(1), 1);
    expect(doc.chunkOf(20), 1);
    expect(doc.chunkOf(21), 2);
    expect(doc.chunkOf(45), 3);
    expect(doc.page(20), isA<PageLoading>());
    expect(doc.page(21), isA<PageLoading>());
    await idle();
    String texts(int n) =>
        (doc.page(n) as PageBlocks).blocks.map((b) => b.text).join(',');
    expect(texts(20), 'p20 b1,p20 b2');
    expect(texts(21), ''); // 21 % 3 == 0: no text on the page.
    expect(texts(22), 'p22 b1');
  });

  test('reads only the chunks asked for, once each', () async {
    final asked = <int>[];
    final cache = ChunkCache((n) async {
      asked.add(n);
      return {};
    });
    cache.get(3);
    cache.get(3);
    await idle();
    cache.get(3);
    expect(asked, [3]);
  });

  test('keeps the 4 most recently used chunks', () async {
    final asked = <int>[];
    var told = 0;
    final cache = ChunkCache((n) async {
      asked.add(n);
      return {};
    })..addListener(() => told++);
    for (final n in [1, 2, 3, 4]) {
      cache.get(n);
    }
    await idle();
    cache.get(1); // 1 is now the newest; 2 is the oldest.
    cache.get(5);
    await idle();
    expect(cache.kept.toSet(), {3, 4, 1, 5});
    expect(told, 5);
    cache.get(2); // Forgotten: read again.
    await idle();
    expect(asked, [1, 2, 3, 4, 5, 2]);
  });

  group('files', () {
    late Directory tmp;
    late ImportFolder folder;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('preview_');
      folder = ImportFolder(tmp);
      await folder.writeManifest(map(pages: 70).toJson());
      for (final c in chunksFor(70)) {
        await folder.writeChunk(c);
      }
    });
    tearDown(() => tmp.delete(recursive: true));

    Future<PageText> pageOf(PreviewDocument doc, int n) async {
      doc.page(n);
      for (var i = 0; i < 100 && doc.page(n) is PageLoading; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return doc.page(n);
    }

    test('reads the map and chunks from disk', () async {
      final doc = await PreviewDocument.open(folder);
      expect(doc.pageCount, 70);
      final page = await pageOf(doc, 41) as PageBlocks;
      expect(page.blocks.map((b) => b.id), ['p41-b1', 'p41-b2']);
      expect(doc.cache.kept, [3]);
    });

    test('a broken or missing chunk affects only its pages', () async {
      File('${folder.chunks.path}/0002.json').writeAsStringSync('{"chunk":');
      File('${folder.chunks.path}/0004.json').deleteSync();
      final doc = await PreviewDocument.open(folder);
      expect(await pageOf(doc, 25), isA<PageBroken>());
      expect(await pageOf(doc, 70), isA<PageBroken>());
      expect(await pageOf(doc, 20), isA<PageBlocks>());
      expect(await pageOf(doc, 41), isA<PageBlocks>());
    });
  });
}
