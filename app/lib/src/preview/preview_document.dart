// The text the preview shows, read chunk by chunk (ST-10 plan 3.3).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/import_store.dart';

/// The blocks of one chunk, by page.
typedef ChunkPages = Map<int, List<Block>>;

/// Reads chunk number `n` (1-based). Throws when it is missing or broken.
typedef ChunkLoader = Future<ChunkPages> Function(int n);

/// What the preview has for one page right now.
sealed class PageText {
  const PageText();
}

/// The page's chunk is being read.
class PageLoading extends PageText {
  const PageLoading();
}

/// The page's blocks, in reading order (may be empty: no text on the page).
class PageBlocks extends PageText {
  const PageBlocks(this.blocks);
  final List<Block> blocks;
}

/// The page's chunk is missing or broken (spec 5).
class PageBroken extends PageText {
  const PageBroken();
}

/// Keeps the last [keep] chunks in memory and reads others when asked.
class ChunkCache extends ChangeNotifier {
  ChunkCache(this._load, {this.keep = 4});

  final ChunkLoader _load;
  final int keep;

  /// Loaded chunks, least recently used first. `null` marks a broken chunk.
  final _kept = <int, ChunkPages?>{}; // Keeps insertion order.
  final _loading = <int>{};
  bool _disposed = false;

  /// The chunks held in memory now (for tests).
  Iterable<int> get kept => _kept.keys;

  /// Whether chunk [n] is in memory; does not start reading it.
  bool has(int n) => _kept.containsKey(n);

  /// Chunk [n]'s pages, or `null` while it is read (reading starts here).
  /// Throws [StateError] for a broken chunk.
  ChunkPages? get(int n) {
    if (_kept.containsKey(n)) {
      final pages = _kept.remove(n);
      _kept[n] = pages; // Most recently used now.
      if (pages == null) throw StateError('chunk $n is broken');
      return pages;
    }
    if (_loading.add(n)) _read(n);
    return null;
  }

  Future<void> _read(int n) async {
    ChunkPages? pages;
    try {
      pages = await _load(n);
    } on Object {
      pages = null;
    }
    if (_disposed) return;
    _loading.remove(n);
    _kept[n] = pages;
    while (_kept.length > keep) {
      _kept.remove(_kept.keys.first);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The map plus the text of each page, for the preview screen.
class PreviewDocument {
  PreviewDocument(this.map, this.cache);

  /// A document held in memory (widget tests).
  factory PreviewDocument.memory(Manifest map, List<TextChunk> chunks) {
    final byNumber = {for (final c in chunks) c.chunk: c};
    return PreviewDocument(
      map,
      ChunkCache((n) async {
        final c = byNumber[n];
        if (c == null) throw StateError('no chunk $n');
        return byPage(c.blocks);
      }),
    );
  }

  /// A document in an ST-09 import folder. The map is read here; chunks are
  /// read off the screen thread as pages are asked for.
  static Future<PreviewDocument> open(ImportFolder folder) async {
    final map = await compute(_readMap, folder.manifest.path);
    final dir = folder.chunks.path;
    return PreviewDocument(
      map,
      ChunkCache((n) => compute(_readChunk, p.join(dir, chunkFileName(n)))),
    );
  }

  final Manifest map;
  final ChunkCache cache;

  int get pageCount => map.totals.pages;

  /// The chunk that holds [page] (1-based).
  int chunkOf(int page) => (page - 1) ~/ map.chunkPages + 1;

  /// [page]'s text now; starts reading its chunk if it is not in memory.
  PageText page(int page) {
    final ChunkPages? pages;
    try {
      pages = cache.get(chunkOf(page));
    } on StateError {
      return const PageBroken();
    }
    if (pages == null) return const PageLoading();
    return PageBlocks(pages[page] ?? const []);
  }

  void dispose() => cache.dispose();
}

/// `chunks/0001.json` naming, as ST-09 writes it.
String chunkFileName(int n) => '${n.toString().padLeft(4, '0')}.json';

/// Groups blocks by page, keeping their order.
ChunkPages byPage(List<Block> blocks) {
  final pages = <int, List<Block>>{};
  for (final b in blocks) {
    (pages[b.page] ??= []).add(b);
  }
  return pages;
}

Manifest _readMap(String path) => Manifest.fromJson(
  jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
);

ChunkPages _readChunk(String path) => byPage(
  TextChunk.fromJson(
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
  ).blocks,
);
