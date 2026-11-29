import '../models/manifest.dart';
import '../models/text_chunk.dart';

/// Supplies blocks without loading the whole document (spec 4.5, plan 3.6).
abstract interface class ChunkSource {
  /// Blocks on [page], in reading order. Empty for pages without blocks.
  Future<List<Block>> blocksForPage(int page);

  /// The block with [id], or null if it does not exist.
  Future<Block?> block(String id);
}

/// A [ChunkSource] over chunks already in memory.
class InMemoryChunkSource implements ChunkSource {
  InMemoryChunkSource(this.manifest, Iterable<TextChunk> chunks)
    : _chunks = {for (final c in chunks) c.chunk: c};

  final Manifest manifest;
  final Map<int, TextChunk> _chunks;

  @override
  Future<List<Block>> blocksForPage(int page) async {
    final chunk = _chunks[manifest.chunkForPage(page)];
    if (chunk == null) return const [];
    return [
      for (final b in chunk.blocks)
        if (b.page == page) b,
    ];
  }

  @override
  Future<Block?> block(String id) async {
    final page = pageOfBlockId(id);
    if (page == null) return null;
    for (final b in await blocksForPage(page)) {
      if (b.id == id) return b;
    }
    return null;
  }
}

/// Wraps a [ChunkSource] and records which chunks were read (for tests).
class CountingChunkSource implements ChunkSource {
  CountingChunkSource(this.manifest, this.inner);

  final Manifest manifest;
  final ChunkSource inner;

  /// Chunk numbers touched, in order of first use.
  final Set<int> chunksRead = {};

  @override
  Future<List<Block>> blocksForPage(int page) {
    chunksRead.add(manifest.chunkForPage(page));
    return inner.blocksForPage(page);
  }

  @override
  Future<Block?> block(String id) {
    final page = pageOfBlockId(id);
    if (page != null) chunksRead.add(manifest.chunkForPage(page));
    return inner.block(id);
  }
}
