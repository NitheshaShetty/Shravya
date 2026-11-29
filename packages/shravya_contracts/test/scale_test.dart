import 'dart:convert';

import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:test/test.dart';

/// Synthetic document at the spec 4.5 limit: 1,000 pages, 500,000 words.
(Manifest, List<TextChunk>) _bigDocument() {
  const pages = 1000;
  const blocksPerPage = 5;
  const wordsPerBlock = 100;
  const chunkPages = 20;
  const pagesPerChapter = 20;
  const docId = '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d';
  const fp =
      'sha256:00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff';
  final words = List.filled(wordsPerBlock, 'word').join(' ');

  final sections = <Section>[];
  final blocksByChunk = <int, List<Block>>{};
  for (var p = 1; p <= pages; p++) {
    final chapter = (p - 1) ~/ pagesPerChapter + 1;
    if ((p - 1) % pagesPerChapter == 0) {
      sections.add(
        Section(
          id: 's$chapter',
          title: 'Chapter $chapter',
          level: 1,
          parent: null,
          startBlock: 'p$p-b1',
          startPage: p,
        ),
      );
    }
    final chunk = (p - 1) ~/ chunkPages + 1;
    for (var b = 1; b <= blocksPerPage; b++) {
      blocksByChunk
          .putIfAbsent(chunk, () => [])
          .add(
            Block(
              id: 'p$p-b$b',
              kind: b == 1 && (p - 1) % pagesPerChapter == 0
                  ? BlockKind.heading
                  : BlockKind.paragraph,
              text: words,
              page: p,
              section: 's$chapter',
              role: BlockRole.body,
              continues: false,
            ),
          );
    }
  }

  final manifest = Manifest(
    schemaVersion: '1.0',
    documentId: docId,
    fingerprint: fp,
    source: const SourceInfo(
      fileName: 'big.pdf',
      format: SourceFormat.pdf,
      sizeBytes: 50000000,
    ),
    title: 'Big document',
    language: 'en',
    extractor: const ExtractorInfo(name: 'synthetic', version: '1.0.0'),
    createdAt: '2026-11-29T18:30:00Z',
    pageKind: PageKind.pdf,
    chunkPages: chunkPages,
    totals: Totals(
      pages: pages,
      sections: sections.length,
      words: pages * blocksPerPage * wordsPerBlock,
    ),
    hasSections: true,
    pages: [
      for (var p = 1; p <= pages; p++)
        PageInfo(n: p, label: '$p', hasText: true, blockCount: blocksPerPage),
    ],
    sections: sections,
  );
  final chunks = [
    for (final e in blocksByChunk.entries)
      TextChunk(
        schemaVersion: '1.0',
        documentId: docId,
        chunk: e.key,
        firstPage: (e.key - 1) * chunkPages + 1,
        lastPage: e.key * chunkPages,
        blocks: e.value,
      ),
  ];
  return (manifest, chunks);
}

void main() {
  final (manifest, chunks) = _bigDocument();

  test('the synthetic document is at the spec 4.5 size', () {
    expect(manifest.pageCount, 1000);
    expect(manifest.totals.words, 500000);
    expect(chunks, hasLength(50));
  });

  test('semantic validation of 1,000 pages finishes in under 2 seconds', () {
    final sw = Stopwatch()..start();
    final errors = validateDocument(manifest, chunks);
    sw.stop();
    printOnFailure('validateDocument took ${sw.elapsedMilliseconds} ms');
    print('validateDocument (1,000 pages): ${sw.elapsedMilliseconds} ms');
    expect(errors, isEmpty);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('the manifest is under 100 KB', () {
    final bytes = utf8.encode(jsonEncode(manifest.toJson())).length;
    print('manifest size: ${(bytes / 1024).toStringAsFixed(1)} KB');
    expect(bytes, lessThan(100 * 1024));
  });

  test('starting from page 900 reads only chunk 45', () async {
    final counting = CountingChunkSource(
      manifest,
      InMemoryChunkSource(manifest, chunks),
    );
    final r = await resolveScope(
      manifest,
      counting,
      const StartFromScope(PageTarget(900)),
    );
    expect(r.start.block, 'p900-b1');
    expect(counting.chunksRead, {45});
  });

  test('restoring a saved position on page 900 reads only chunk 45', () async {
    final counting = CountingChunkSource(
      manifest,
      InMemoryChunkSource(manifest, chunks),
    );
    final r = await restorePosition(
      manifest,
      counting,
      Position(
        documentId: manifest.documentId,
        fingerprint: manifest.fingerprint,
        block: 'p900-b3',
        offset: 50,
        page: 900,
        section: 's45',
        updatedAt: '2026-11-29T19:05:00Z',
      ),
    );
    expect(r.step, 1);
    expect(counting.chunksRead, {45});
  });
}
