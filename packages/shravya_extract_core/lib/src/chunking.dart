import 'package:shravya_contracts/shravya_contracts.dart';

import 'extractor.dart';

/// One block of a page, before it gets its ID. [text] is already normalised
/// and not empty. [extra] carries extractor-specific facts kept outside the
/// map (PDF font styles, DOCX heading levels).
class PendingBlock<T> {
  PendingBlock(this.kind, this.text, {this.continues = false, this.extra});

  final BlockKind kind;
  final String text;

  /// Set by the extractor, possibly after the next page is known (PDF).
  bool continues;
  final T? extra;
}

/// A page waiting to be sent in a chunk.
class PendingPage<T> {
  PendingPage(this.n, this.label, this.blocks);
  final int n;
  final String? label;
  final List<PendingBlock<T>> blocks;
}

/// Assembles pages into chunks of `chunkPages` pages and sends them to the
/// sink in order (ST-02 plan 4.6, ST-03 plan 4.6).
///
/// A chunk is sent once a page after it has been added, so the extractor can
/// still change `continues` on the chunk's last page, or at [flush] with
/// `end: true`. The total page count is not needed in advance.
class ChunkAssembler<T> {
  ChunkAssembler({
    required this.input,
    required this.options,
    required this.sink,
    this.onBlock,
  });

  final ExtractionInput input;
  final ExtractionOptions options;
  final ExtractionSink sink;

  /// Called for each block as its chunk is sent, with its ID and [PendingBlock.extra].
  final void Function(String id, T? extra)? onBlock;

  final List<PendingPage<T>> _pending = [];
  final List<PageInfo> pageInfos = [];

  /// Chunks sent so far; kept only when `options.validateOutput` is on.
  final List<TextChunk> sentChunks = [];

  /// The first 5,000 or so characters of text, for language detection.
  final StringBuffer languageSample = StringBuffer();
  int words = 0;
  int _nextChunk = 1;

  /// Pages added so far.
  int get pageCount => pageInfos.length;

  /// The last page added that has not been sent yet, or null.
  PendingPage<T>? get lastPending => _pending.isEmpty ? null : _pending.last;

  /// Adds the next page. [blocks] must be normalised and non-empty.
  void addPage({String? label, required List<PendingBlock<T>> blocks}) {
    final n = pageInfos.length + 1;
    for (final b in blocks) {
      words += b.text.split(' ').length;
      if (languageSample.length < 5000) languageSample.write('${b.text} ');
    }
    pageInfos.add(
      PageInfo(
        n: n,
        label: label,
        hasText: blocks.isNotEmpty,
        blockCount: blocks.length,
      ),
    );
    _pending.add(PendingPage(n, label, blocks));
  }

  /// Sends every chunk that is complete: all its pages added and a later page
  /// added too, or [end] is true (then the rest is sent).
  Future<void> flush({bool end = false}) async {
    while (_pending.isNotEmpty) {
      final first = (_nextChunk - 1) * options.chunkPages + 1;
      final full = _nextChunk * options.chunkPages;
      final added = pageInfos.length;
      if (!end && added <= full) return;
      final last = full < added ? full : added;
      final pages = _pending.where((p) => p.n <= last).toList();
      _pending.removeWhere((p) => p.n <= last);
      final chunk = TextChunk(
        schemaVersion: '1.0',
        documentId: input.documentId,
        chunk: _nextChunk,
        firstPage: first,
        lastPage: last,
        blocks: [
          for (final p in pages)
            for (var i = 0; i < p.blocks.length; i++) _block(p, i),
        ],
      );
      if (options.validateOutput) sentChunks.add(chunk);
      await sink.addChunk(chunk);
      _nextChunk++;
    }
  }

  Block _block(PendingPage<T> p, int i) {
    final id = 'p${p.n}-b${i + 1}';
    final b = p.blocks[i];
    onBlock?.call(id, b.extra);
    return Block(
      id: id,
      kind: b.kind,
      text: b.text,
      page: p.n,
      section: null,
      role: BlockRole.body,
      continues: b.continues,
    );
  }
}

/// The metadata title when it is meaningful, else the file name without its
/// extension (ST-02 spec 4.5, ST-03 spec 4.5).
String pickTitle(String? meta, String fileName) {
  final t = meta?.trim() ?? '';
  final lower = t.toLowerCase();
  final useless =
      t.isEmpty ||
      lower == 'untitled' ||
      lower.startsWith('untitled') ||
      lower.startsWith('microsoft word - ') ||
      lower.startsWith('microsoft powerpoint - ');
  if (!useless) return t;
  final dot = fileName.lastIndexOf('.');
  final base = dot > 0 ? fileName.substring(0, dot) : fileName;
  return base.isEmpty ? fileName : base;
}

/// `createdAt` format for manifests: UTC to the second, `...Z`.
String manifestTimestamp(DateTime utc) =>
    '${utc.toUtc().toIso8601String().split('.').first.replaceAll('Z', '')}Z';
