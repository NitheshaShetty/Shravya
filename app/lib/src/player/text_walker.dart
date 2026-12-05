// The text walker: the places reading can start, page by page, with how
// much spoken text lies between them (ST-14 spec 4.7, 4.8; plan 3.2).
import 'package:flutter/foundation.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../reading/speech_chunk.dart';

/// A place reading can start: a sentence start, or a cut point in a long
/// sentence (ST-13 cuts sentences over 400 characters).
@immutable
class Stop {
  const Stop({
    required this.block,
    required this.offset,
    required this.page,
    required this.section,
    required this.at,
  });

  final String block;

  /// In the block's text.
  final int offset;
  final int page;
  final String? section;

  /// Spoken characters on this page before this stop.
  final int at;

  @override
  bool operator ==(Object other) =>
      other is Stop && other.block == block && other.offset == offset;

  @override
  int get hashCode => Object.hash(block, offset);

  @override
  String toString() => 'Stop($block:$offset)';
}

/// The stops of one page, and how many spoken characters it has.
@immutable
class PageStops {
  const PageStops(this.page, this.stops, this.length);
  final int page;
  final List<Stop> stops;
  final int length;
}

/// Reading order of two places: negative when ([blockA], [offsetA]) comes
/// first.
int compareAt(String blockA, int offsetA, String blockB, int offsetB) {
  final pa = pageOfBlockId(blockA) ?? 0, pb = pageOfBlockId(blockB) ?? 0;
  if (pa != pb) return pa.compareTo(pb);
  final ia = indexOfBlockId(blockA) ?? 0, ib = indexOfBlockId(blockB) ?? 0;
  if (ia != ib) return ia.compareTo(ib);
  return offsetA.compareTo(offsetB);
}

/// How far jumps may go (spec 3). Null means the document's own start or
/// end.
@immutable
class ScopeEdges {
  const ScopeEdges({this.startBlock, this.startOffset = 0, this.endBlock});

  /// "Section only" and page ranges keep jumps inside the scope; every
  /// other scope may go back to the document's start (PRD 8.7.1).
  factory ScopeEdges.of(Scope? scope, ResolvedScope? resolved) {
    if (resolved == null) return const ScopeEdges();
    final inside = scope is SectionOnlyScope || scope is PageRangeScope;
    return ScopeEdges(
      startBlock: inside ? resolved.start.block : null,
      startOffset: inside ? resolved.start.offset : 0,
      endBlock: resolved.endBlock,
    );
  }

  final String? startBlock;
  final int startOffset;

  /// The last block, inclusive.
  final String? endBlock;

  int? get firstPage => startBlock == null ? null : pageOfBlockId(startBlock!);
  int? get lastPage => endBlock == null ? null : pageOfBlockId(endBlock!);

  /// Whether [s] is inside the edges.
  bool holds(Stop s) {
    final a = startBlock;
    if (a != null && compareAt(s.block, s.offset, a, startOffset) < 0) {
      return false;
    }
    final e = endBlock;
    if (e != null && compareAt(s.block, 0, e, 0) > 0) return false;
    return true;
  }
}

/// Reads the stops of a page through the preview's chunk cache.
class TextWalker {
  TextWalker(this.source, this.pageCount);

  final ChunkSource source;
  final int pageCount;
  final _pages = <int, PageStops>{};

  /// The page's stops, made with ST-13's chunker so they are the places
  /// reading can start. Pages with nothing to speak have none.
  Future<PageStops> page(int page) async {
    final kept = _pages[page];
    if (kept != null) return kept;
    final blocks = (await source.blocksForPage(page))
        .where((b) => b.isSpoken)
        .toList();
    final stops = <Stop>[];
    var length = 0;
    for (final c in chunkBlocks(blocks)) {
      for (final s in c.sentenceStarts) {
        final part = c.partAt(s);
        stops.add(
          Stop(
            block: part.block,
            offset: part.start + (s - part.at),
            page: part.page,
            section: part.section,
            at: length + s,
          ),
        );
      }
      length += c.text.length;
    }
    final out = PageStops(page, List.unmodifiable(stops), length);
    if (_pages.length > 16) _pages.remove(_pages.keys.first);
    return _pages[page] = out;
  }

  /// The first spoken block at or after [block] (on its page or later), as
  /// a stop at offset 0; null when there is none up to [lastPage].
  Future<Stop?> firstStopFrom(String block, {int? lastPage}) async {
    final from = pageOfBlockId(block) ?? 1;
    final last = lastPage ?? pageCount;
    for (var p = from; p <= last; p++) {
      for (final s in (await page(p)).stops) {
        if (compareAt(s.block, s.offset, block, 0) >= 0) return s;
      }
    }
    return null;
  }
}
