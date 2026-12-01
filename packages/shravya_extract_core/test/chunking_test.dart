import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

void main() {
  ChunkAssembler<int> assembler(
    RecordingSink sink, [
    Map<String, int?>? seen,
  ]) => ChunkAssembler<int>(
    input: fakeInput('pages=1'),
    options: const ExtractionOptions(validateOutput: true),
    sink: sink,
    onBlock: (id, extra) => seen?[id] = extra,
  );

  List<PendingBlock<int>> page(int n) => [
    PendingBlock(BlockKind.paragraph, 'Page $n text.', extra: n),
  ];

  test('a chunk is sent only once a later page is added', () async {
    final sink = RecordingSink();
    final a = assembler(sink);
    for (var p = 1; p <= 20; p++) {
      a.addPage(blocks: page(p));
      await a.flush();
    }
    expect(sink.events, isEmpty);
    a.addPage(blocks: page(21));
    await a.flush();
    expect(sink.events, ['chunk 1']);
    expect(sink.chunks.single.lastPage, 20);
  });

  test('45 pages make chunks 1-20, 21-40, 41-45 with IDs per page', () async {
    final sink = RecordingSink();
    final seen = <String, int?>{};
    final a = assembler(sink, seen);
    for (var p = 1; p <= 45; p++) {
      a.addPage(blocks: page(p));
      await a.flush();
    }
    await a.flush(end: true);
    expect(
      [for (final c in sink.chunks) '${c.firstPage}-${c.lastPage}'],
      ['1-20', '21-40', '41-45'],
    );
    expect(sink.chunks.last.blocks.last.id, 'p45-b1');
    expect(seen['p42-b1'], 42);
    expect(a.words, 45 * 3);
    expect(a.pageInfos.length, 45);
  });

  test('continues can still be set on the last unsent page', () async {
    final sink = RecordingSink();
    final a = assembler(sink);
    a.addPage(blocks: page(1));
    a.lastPending!.blocks.single.continues = true;
    a.addPage(blocks: page(2));
    await a.flush(end: true);
    expect(sink.chunks.single.blocks.first.continues, isTrue);
    expect(sink.chunks.single.blocks.last.continues, isFalse);
  });

  test('an empty page has hasText false', () {
    final a = assembler(RecordingSink())..addPage(blocks: []);
    expect(a.pageInfos.single.hasText, isFalse);
    expect(a.pageInfos.single.blockCount, 0);
  });

  test('pickTitle and manifestTimestamp', () {
    expect(pickTitle('Microsoft Word - draft.docx', 'Plan.docx'), 'Plan');
    expect(pickTitle('Annual Report', 'x.pdf'), 'Annual Report');
    expect(
      manifestTimestamp(DateTime.utc(2026, 12, 1, 9, 5, 7, 123)),
      '2026-12-01T09:05:07Z',
    );
  });
}
