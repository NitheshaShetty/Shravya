// The chunk feed (ST-13 task A2, spec 4.1 and 4.6, plan 3.2).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/chunk_feed.dart';
import 'package:shravya/src/reading/speech_chunk.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/sample.dart';
import 'speech_chunk_test.dart' show b;

/// Pages held in memory; counts the pages read.
class CountingSource implements ChunkSource {
  CountingSource(this.pages);
  final Map<int, List<Block>> pages;
  final read = <int>[];

  @override
  Future<List<Block>> blocksForPage(int page) async {
    read.add(page);
    return pages[page] ?? const [];
  }

  @override
  Future<Block?> block(String id) async {
    for (final b in pages[pageOfBlockId(id)] ?? const <Block>[]) {
      if (b.id == id) return b;
    }
    return null;
  }
}

Future<List<SpeechChunk>> all(ChunkFeed feed) async {
  final out = <SpeechChunk>[];
  for (var c = await feed.next(); c != null; c = await feed.next()) {
    out.add(c);
  }
  return out;
}

void main() {
  test('reads only the pages it needs', () async {
    final source = CountingSource({
      for (var p = 1; p <= 100; p++) p: [b('p$p-b1', 'Page $p text.')],
    });
    final feed = ChunkFeed(source, pageCount: 100, startBlock: 'p40-b1');
    final c = await feed.next();
    expect(c!.text, 'Page 40 text.');
    expect(source.read, [40]);
    await feed.next();
    expect(source.read, [40, 41]);
  });

  test('a split paragraph reads the next page in the same step', () async {
    final source = CountingSource({
      1: [b('p1-b1', 'It runs', continues: true)],
      2: [b('p2-b1', 'on. Next.')],
      3: [b('p3-b1', 'Three.')],
    });
    final feed = ChunkFeed(source, pageCount: 3, startBlock: 'p1-b1');
    expect((await feed.next())!.text, 'It runs on. ');
    expect(source.read, [1, 2]);
    expect((await all(feed)).map((c) => c.text), ['Next.', 'Three.']);
  });

  test('pages with nothing to speak are attached to the next chunk', () async {
    final source = CountingSource({
      1: [b('p1-b1', 'One.')],
      2: const [],
      3: [b('p3-b1', 'Header', role: BlockRole.header)],
      4: [b('p4-b1', 'Four.'), b('p4-b2', 'Four again.')],
      5: const [],
      6: [b('p6-b1', 'Six.')],
    });
    final chunks = await all(
      ChunkFeed(source, pageCount: 6, startBlock: 'p1-b1'),
    );
    expect(chunks.map((c) => (c.text, c.skipped)), [
      ('One.', null),
      ('Four.', const SkippedPages(2, 3)),
      ('Four again.', null),
      ('Six.', const SkippedPages(5, 5)),
    ]);
  });

  test(
    'pages skipped before the start are told with the first chunk',
    () async {
      final source = CountingSource({
        3: [b('p3-b1', 'Three.')],
      });
      final c = await ChunkFeed(
        source,
        pageCount: 3,
        startBlock: 'p3-b1',
        skippedBefore: [1, 2],
      ).next();
      expect(c!.skipped, const SkippedPages(1, 2));
    },
  );

  test('stops after the end block; the end of the document', () async {
    final source = CountingSource({
      1: [b('p1-b1', 'One.'), b('p1-b2', 'Two.')],
      2: [b('p2-b1', 'Three.')],
    });
    final stop = await all(
      ChunkFeed(source, pageCount: 2, startBlock: 'p1-b1', endBlock: 'p1-b1'),
    );
    expect(stop.map((c) => c.text), ['One.']);
    expect(source.read, [1]);
    final end = await all(ChunkFeed(source, pageCount: 2, startBlock: 'p1-b2'));
    expect(end.map((c) => c.text), ['Two.', 'Three.']);
  });

  group('each ST-11 scope kind', () {
    final doc = sampleDoc();
    final source = PreviewChunkSource(doc);

    Future<(String, String, String)> run(Scope scope) async {
      final resolved = await resolveScope(doc.map, source, scope);
      final chunks = await all(ChunkFeed.scope(source, doc.map, resolved));
      return (
        chunks.first.parts.first.block,
        chunks.last.parts.last.block,
        [
          for (final c in chunks)
            if (c.skipped case final s?) '${s.first}-${s.last}',
        ].join(' '),
      );
    }

    test('whole document: page 2 has no text', () async {
      expect(await run(const WholeScope()), ('p1-b2', 'p12-b4', '2-2'));
    });
    test('start from a page with no text moves on, and says so', () async {
      expect(await run(const StartFromScope(PageTarget(2))), (
        'p3-b2',
        'p12-b4',
        '2-2',
      ));
    });
    test('start from a section', () async {
      expect(await run(const StartFromScope(SectionTarget('s3'))), (
        'p6-b2',
        'p12-b4',
        '',
      ));
    });
    test('a tapped block', () async {
      expect(await run(const StartFromScope(BlockTarget('p7-b3'))), (
        'p7-b3',
        'p12-b4',
        '',
      ));
    });
    test('one section only', () async {
      expect(await run(const SectionOnlyScope('s3')), ('p6-b2', 'p8-b4', ''));
    });
    test('a page range', () async {
      expect(await run(const PageRangeScope(4, 5)), ('p4-b2', 'p5-b4', ''));
    });
    // ST-16 A1: Go to page starts on the page's first block, which may not
    // be spoken.
    Future<(String, String)> from(String block) async {
      final resolved = await resolveScope(doc.map, source, const WholeScope());
      final chunks = await all(
        ChunkFeed.scope(source, doc.map, resolved, startBlock: block),
      );
      return (
        chunks.first.parts.first.block,
        [
          for (final c in chunks)
            if (c.skipped case final s?) '${s.first}-${s.last}',
        ].join(' '),
      );
    }

    test('starting on a header reads the page from its first text', () async {
      expect(await from('p6-b1'), ('p6-b2', ''));
    });
    test('starting on a page with no text moves on, and says so', () async {
      expect(await from('p2-b1'), ('p3-b2', '2-2'));
    });
    test(
      'starting on a page number at the end goes to the next page',
      () async {
        expect((await from('p6-b5')).$1, 'p7-b2');
      },
    );

    test('a position inside the scope', () async {
      final resolved = await resolveScope(
        doc.map,
        source,
        const SectionOnlyScope('s3'),
      );
      final first = await ChunkFeed.scope(
        source,
        doc.map,
        resolved,
        startBlock: 'p7-b2',
        startOffset: 40,
      ).next();
      expect(first!.parts.single.block, 'p7-b2');
      expect(first.parts.single.start, 33);
    });
  });
}
