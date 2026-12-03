import 'package:shravya_contracts/shravya_contracts.dart';

import 'extractor.dart';
import 'sections.dart';

/// One block of a page, before it gets its ID. [text] is already normalised
/// and not empty. [extra] carries extractor-specific facts kept outside the
/// map (PDF font styles, DOCX heading levels).
class PendingBlock<T> {
  PendingBlock(
    this.kind,
    this.text, {
    this.continues = false,
    this.extra,
    this.startsSection,
    this.role = BlockRole.body,
  });

  /// Settable: a PDF block found to start a section becomes a `heading`
  /// before it is sent (ST-05 plan 4.3, 4.4).
  BlockKind kind;

  /// Settable: a word split over a page break moves to the page where it
  /// starts (ST-06 plan 4.3). Only the page not yet added may lose a block.
  String text;

  /// Header, footer, page number or reference (ST-06). Every role but
  /// `body` is left out of speech by default; the text stays in the map.
  /// Can be set up to the moment the block's chunk is sent.
  BlockRole role;

  /// Set when this block starts a section (ST-05 plan 4.1). Can be set up to
  /// the moment the block's chunk is sent.
  SectionStart? startsSection;

  /// Set by the extractor, possibly after the next page is known (PDF).
  bool continues;
  final T? extra;
}

/// A page waiting to be sent in a chunk.
class PendingPage<T> {
  PendingPage(this.n, this.label, this.blocks, {this.pictures = false});
  final int n;
  final String? label;
  final List<PendingBlock<T>> blocks;

  /// The page holds a picture (ST-07 plan 4.3). Only needs to be right for
  /// pages without readable text.
  final bool pictures;
}

/// The schema version of maps and chunks written by the extractors.
const mapSchemaVersion = '1.1';

/// Roles whose text is meant to be read (ST-07 spec 3): body and reference.
bool isReadableRole(BlockRole r) =>
    r == BlockRole.body || r == BlockRole.reference;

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

  /// Sections, built as blocks are sent (ST-05 plan 4.1).
  final SectionTracker _sections = SectionTracker();

  /// Sections opened so far, in document order. Complete after the last
  /// flush.
  List<Section> get sections => _sections.sections;

  /// The pages added but not yet sent, oldest first. Their blocks can still
  /// be changed (`continues`, `kind`, `startsSection`).
  List<PendingPage<T>> get pending => List.unmodifiable(_pending);

  /// Chunks sent so far; kept only when `options.validateOutput` is on.
  final List<TextChunk> sentChunks = [];

  /// The first 5,000 or so characters of text, for language detection.
  final StringBuffer languageSample = StringBuffer();
  int words = 0;

  /// Words and characters in blocks with a readable role, counted as chunks
  /// are sent (ST-07 plan 4.2). Final after the last flush.
  int readableWords = 0;
  int readableChars = 0;
  int _nextChunk = 1;

  /// Pages added so far.
  int get pageCount => pageInfos.length;

  /// The last page added that has not been sent yet, or null.
  PendingPage<T>? get lastPending => _pending.isEmpty ? null : _pending.last;

  /// Adds the next page. [blocks] must be normalised and non-empty.
  /// [pictures]: the page holds a picture (ST-07).
  void addPage({
    String? label,
    required List<PendingBlock<T>> blocks,
    bool pictures = false,
  }) {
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
    _pending.add(PendingPage(n, label, blocks, pictures: pictures));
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
      final blocks = <Block>[];
      for (final p in pages) {
        final onPage = [for (var i = 0; i < p.blocks.length; i++) _block(p, i)];
        blocks.addAll(onPage);
        _setContent(p, onPage);
      }
      final chunk = TextChunk(
        schemaVersion: mapSchemaVersion,
        documentId: input.documentId,
        chunk: _nextChunk,
        firstPage: first,
        lastPage: last,
        blocks: blocks,
      );
      if (options.validateOutput) sentChunks.add(chunk);
      await sink.addChunk(chunk);
      _nextChunk++;
    }
  }

  /// The page's content, now that its roles are final (ST-07 plan 4.2), and
  /// the readable words and characters.
  void _setContent(PendingPage<T> p, List<Block> onPage) {
    var text = false;
    for (final b in onPage) {
      if (!isReadableRole(b.role)) continue;
      text = true;
      readableWords += b.text.split(' ').length;
      readableChars += b.text.length;
    }
    final old = pageInfos[p.n - 1];
    pageInfos[p.n - 1] = PageInfo(
      n: old.n,
      label: old.label,
      hasText: old.hasText,
      blockCount: old.blockCount,
      content: text
          ? PageContent.text
          : (p.pictures ? PageContent.pictureOnly : PageContent.blank),
    );
  }

  /// The report for a finished extraction: [pictures] found (DOCX: all;
  /// PDF: on pages without readable text; TXT: none).
  ExtractionReport report({
    required int unmappedChars,
    required Duration elapsed,
    int pictures = 0,
  }) => ExtractionReport(
    unmappedChars: unmappedChars,
    pagesWithoutText: pageInfos.where((p) => !p.hasText).length,
    readableWords: readableWords,
    readableChars: readableChars,
    pictures: pictures,
    elapsed: elapsed,
  );

  Block _block(PendingPage<T> p, int i) {
    final id = 'p${p.n}-b${i + 1}';
    final b = p.blocks[i];
    onBlock?.call(id, b.extra);
    // A flagged block (header, footer…) never starts a section (ST-06 4.1).
    final mark = b.role == BlockRole.body ? b.startsSection : null;
    final section = _sections.onBlock(id, p.n, mark);
    // Body text inside a references section, after its heading, is
    // `reference` (ST-06 spec 4.5).
    final role =
        b.role == BlockRole.body && mark == null && _sections.inReferences
        ? BlockRole.reference
        : b.role;
    return Block(
      id: id,
      kind: b.kind,
      text: b.text,
      page: p.n,
      section: section,
      role: role,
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
