// The chunker (ST-13 task A1, spec 4.1, plan 3.1).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shravya/src/import/document_reader.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/reading/speech_chunk.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';

import '../import/files.dart';

Block b(
  String id,
  String text, {
  BlockKind kind = BlockKind.paragraph,
  BlockRole role = BlockRole.body,
  bool continues = false,
  String? section = 's1',
}) => Block(
  id: id,
  kind: kind,
  text: text,
  page: pageOfBlockId(id) ?? 1,
  section: section,
  role: role,
  continues: continues,
);

List<String> texts(List<SpeechChunk> c) => [for (final x in c) x.text];

/// Every chunk is short enough, every part's text is the block's text, and
/// the parts of each block put back together give its text from [from].
void checkCover(List<Block> blocks, List<SpeechChunk> chunks) {
  final byId = {for (final x in blocks) x.id: x};
  final got = <String, StringBuffer>{};
  final ends = <String, int>{};
  for (final c in chunks) {
    expect(c.text.length, lessThanOrEqualTo(maxChunkLength));
    expect(c.sentenceStarts.first, 0);
    for (final part in c.parts) {
      final block = byId[part.block]!;
      final piece = block.text.substring(part.start, part.end);
      expect(
        c.text.substring(part.at, part.at + piece.length),
        piece,
        reason: '$part in $c',
      );
      // In order, with nothing left out.
      expect(part.start, ends[part.block] ?? 0, reason: '$part');
      ends[part.block] = part.end;
      (got[part.block] ??= StringBuffer()).write(piece);
    }
  }
  for (final block in blocks.where((x) => x.isSpoken)) {
    if (block.text.trim().isEmpty) continue;
    expect(got[block.id]?.toString(), block.text, reason: block.id);
  }
}

void main() {
  test('one chunk per block when sentences are short', () {
    final blocks = [
      b('p1-b1', 'Overview', kind: BlockKind.heading),
      b('p1-b2', 'One. Two? Three!'),
    ];
    final c = chunkBlocks(blocks);
    expect(texts(c), ['Overview', 'One. Two? Three!']);
    expect(c[1].sentenceStarts, [0, 5, 10]);
    checkCover(blocks, c);
  });

  test('only body blocks are read', () {
    final blocks = [
      b('p1-b1', 'Running header', role: BlockRole.header),
      b('p1-b2', 'Body text.'),
      b('p1-b3', '7', role: BlockRole.pageNumber),
      b('p1-b4', '[1] A reference.', role: BlockRole.reference),
    ];
    expect(texts(chunkBlocks(blocks)), ['Body text.']);
  });

  test('the Hindi danda ends a sentence; abbreviations and numbers do not', () {
    final hindi = b('p1-b1', 'यह पहला वाक्य है। यह दूसरा है।');
    expect(sentenceStartsIn(hindi.text, hindi.kind), [0, 18]);
    final abbr = b('p1-b2', 'See Dr. Rao, e.g. on Monday. Then go.');
    expect(sentenceStartsIn(abbr.text, abbr.kind), [0, 29]);
    final number = b('p1-b3', '3. Pricing is in three tiers. Done.');
    expect(sentenceStartsIn(number.text, number.kind), [0, 30]);
    final heading = b('p1-b4', '3. Pricing. More', kind: BlockKind.heading);
    expect(sentenceStartsIn(heading.text, heading.kind), [0]);
  });

  test('short sentences are joined up to 400 characters', () {
    final s = 'This sentence is exactly fifty characters long ok. ';
    expect(s.length, 51);
    final blocks = [b('p1-b1', s * 10)];
    final c = chunkBlocks(blocks);
    expect(c.map((x) => x.text.length), [357, 153]);
    expect(c[0].sentenceStarts, [0, 51, 102, 153, 204, 255, 306]);
    checkCover(blocks, c);
  });

  test('a long sentence is cut at punctuation, then at a space', () {
    final clause = '${'word ' * 30}and so on, ';
    final long = '${clause * 4}the end.';
    final blocks = [b('p1-b1', long)];
    final c = chunkBlocks(blocks);
    expect(c.length, greaterThan(1));
    for (final x in c.take(c.length - 1)) {
      expect(x.text, endsWith(', '));
    }
    checkCover(blocks, c);

    final noCommas = '${'longword ' * 100}end.';
    final c2 = chunkBlocks([b('p1-b1', noCommas)]);
    for (final x in c2.take(c2.length - 1)) {
      expect(x.text, endsWith(' '));
    }
    checkCover([b('p1-b1', noCommas)], c2);

    final noSpaces = 'x' * 900;
    final c3 = chunkBlocks([b('p1-b1', noSpaces)]);
    expect(c3.map((x) => x.text.length), [400, 400, 100]);
  });

  test('a sentence over a page break is one chunk with two parts', () {
    final blocks = [
      b('p1-b1', 'First sentence. The second one runs', continues: true),
      b('p1-b2', 'Page footer', role: BlockRole.footer),
      b('p2-b1', 'Running header', role: BlockRole.header),
      b('p2-b2', 'over the page. Third.'),
    ];
    final c = chunkBlocks(blocks);
    expect(texts(c), [
      'First sentence. ',
      'The second one runs over the page. ',
      'Third.',
    ]);
    expect(c[1].parts, [
      const ChunkPart(
        block: 'p1-b1',
        start: 16,
        end: 35,
        page: 1,
        section: 's1',
        at: 0,
      ),
      const ChunkPart(
        block: 'p2-b2',
        start: 0,
        end: 15,
        page: 2,
        section: 's1',
        at: 20,
      ),
    ]);
    expect(c[1].partAt(25).block, 'p2-b2');
    expect(c[1].partAt(3).block, 'p1-b1');
    checkCover(blocks, c);
  });

  test('a split paragraph is not joined past the end block', () {
    final blocks = [b('p1-b1', 'Runs', continues: true), b('p2-b1', 'on.')];
    expect(texts(chunkBlocks(blocks, endBlock: 'p1-b1')), ['Runs']);
  });

  test('a start offset begins at its sentence; the end block stops', () {
    final blocks = [
      b('p1-b1', 'Skipped.'),
      b('p1-b2', 'One sentence. Two sentence. Three.'),
      b('p1-b3', 'Last one.'),
      b('p1-b4', 'Not read.'),
    ];
    final c = chunkBlocks(
      blocks,
      startBlock: 'p1-b2',
      startOffset: 18,
      endBlock: 'p1-b3',
    );
    expect(texts(c), ['Two sentence. Three.', 'Last one.']);
    expect(c[0].parts.single.start, 14);
    expect(c[0].sentenceStarts, [0, 14]);
    expect(c[0].sentenceAt(16), 14);
    expect(chunkBlocks(blocks, startBlock: 'nope'), isEmpty);
  });

  test('empty blocks are passed over', () {
    final blocks = [b('p1-b1', '   '), b('p1-b2', 'Text.')];
    expect(texts(chunkBlocks(blocks)), ['Text.']);
    expect(chunkBlocks(const []), isEmpty);
  });

  group('corpus documents', () {
    late ExtractorDocumentReader reader;
    setUpAll(() => reader = ExtractorDocumentReader());
    tearDownAll(() => reader.close());

    var n = 0;
    for (final (path, type) in [
      (corpusPdf, DocType.pdf),
      (corpusDocx, DocType.docx),
      (corpusTxt, DocType.txt),
    ]) {
      test('${type.name}: every body block is covered exactly', () async {
        final store = ImportStore(Directory(p.join(tempDir().path, 'i')));
        final id =
            '00000000-0000-4000-8000-${(++n).toString().padLeft(12, '0')}';
        final folder = await store.create(id);
        await store.bringIn(folder, path, type.extension);
        final sink = StoreSink(folder, CancelToken());
        await reader.read(
          type,
          ExtractionInput(
            path: folder.source(type.extension).path,
            fileName: p.basename(path),
            documentId: id,
          ),
          sink,
          cancel: sink.cancel,
        );
        final blocks = <Block>[];
        for (final f
            in folder.chunks.listSync().whereType<File>().toList()
              ..sort((a, b) => a.path.compareTo(b.path))) {
          blocks.addAll(
            TextChunk.fromJson(
              jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
            ).blocks,
          );
        }
        final chunks = chunkBlocks(blocks);
        expect(chunks.length, greaterThan(50));
        checkCover(blocks, chunks);
      }, timeout: const Timeout(Duration(minutes: 2)));
    }
  });
}
