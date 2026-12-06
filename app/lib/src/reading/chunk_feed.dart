// The chunk feed: speech chunks one at a time, read page by page through
// the preview's chunk cache (ST-13 spec 4.1, 4.6; plan 3.2).
import 'dart:collection';

import 'package:shravya_contracts/shravya_contracts.dart';

import 'speech_chunk.dart';

/// Gives the speech chunks from a start block to an end block, reading only
/// the pages it needs. Pages with nothing to speak are attached to the next
/// chunk as [SpeechChunk.skipped].
class ChunkFeed {
  ChunkFeed(
    this.source, {
    required this.pageCount,
    required String startBlock,
    int startOffset = 0,
    this.endBlock,
    List<int> skippedBefore = const [],
  }) : _startBlock = startBlock,
       // ignore: prefer_initializing_formals
       _startOffset = startOffset,
       _page = pageOfBlockId(startBlock) ?? 1,
       _skipped = skippedBefore.isEmpty
           ? null
           : SkippedPages(skippedBefore.first, skippedBefore.last);

  /// A feed for a resolved ST-01 scope (or a position inside one).
  factory ChunkFeed.scope(
    ChunkSource source,
    Manifest map,
    ResolvedScope scope, {
    String? startBlock,
    int? startOffset,
  }) => ChunkFeed(
    source,
    pageCount: map.totals.pages,
    startBlock: startBlock ?? scope.start.block,
    startOffset: startOffset ?? scope.start.offset,
    endBlock: scope.endBlock,
    skippedBefore: startBlock == null ? scope.skippedPages : const [],
  );

  final ChunkSource source;
  final int pageCount;

  /// The last block to read, inclusive; null reads to the end.
  final String? endBlock;

  String? _startBlock;
  int _startOffset;
  int _page;
  SkippedPages? _skipped;
  bool _done = false;
  final _ready = Queue<SpeechChunk>();

  /// The next chunk, or null at the end.
  Future<SpeechChunk?> next() async {
    while (_ready.isEmpty && !_done) {
      await _readGroup();
    }
    return _ready.isEmpty ? null : _ready.removeFirst();
  }

  /// Reads the next page (and the pages a split paragraph runs onto), and
  /// turns them into chunks.
  Future<void> _readGroup() async {
    if (_page > pageCount) {
      _done = true;
      return;
    }
    final page = _page++;
    final blocks = await source.blocksForPage(page);
    final first = blocks.where((b) => b.isSpoken).toList();
    // A start block that is not spoken (a header, a page number: ST-16's Go
    // to page starts on a page's first block) starts at the next spoken
    // text after it.
    final start = _startBlock;
    if (start != null && !first.any((b) => b.id == start)) {
      final at = blocks.indexWhere((b) => b.id == start);
      final after = at < 0
          ? null
          : blocks
                .skip(at + 1)
                .where((b) => b.isSpoken && b.text.trim().isNotEmpty)
                .firstOrNull;
      _startOffset = 0;
      _startBlock = after?.id;
      // Text only before the start: go on to the next page, with no note.
      if (after == null &&
          at >= 0 &&
          first.any((b) => b.text.trim().isNotEmpty)) {
        if (first.any((b) => b.id == endBlock)) _done = true;
        return;
      }
    }
    if (_startBlock != null) {
      final i = first.indexWhere((b) => b.id == _startBlock);
      if (i > 0) first.removeRange(0, i);
    }
    if (first.every((b) => b.text.trim().isEmpty)) {
      _skip(page);
      if (first.any((b) => b.id == endBlock)) _done = true;
      return;
    }
    final group = [...first];
    bool ends() => group.any((b) => b.id == endBlock);
    // A paragraph split at the page break goes on onto the next page.
    while (!ends() && group.last.continues && _page <= pageCount) {
      final more = (await source.blocksForPage(_page))
          .where((b) => b.isSpoken)
          .toList();
      if (more.isEmpty) break;
      group.addAll(more);
      _page++;
    }
    final chunks = chunkBlocks(
      group,
      startBlock: _startBlock,
      startOffset: _startOffset,
      endBlock: endBlock,
    );
    _startBlock = null;
    _startOffset = 0;
    if (ends()) _done = true;
    for (final (i, c) in chunks.indexed) {
      _ready.add(i == 0 ? c.withSkipped(_skipped) : c);
    }
    if (chunks.isNotEmpty) _skipped = null;
  }

  void _skip(int page) {
    final s = _skipped;
    _skipped = s == null
        ? SkippedPages(page, page)
        : SkippedPages(s.first, page);
  }
}
