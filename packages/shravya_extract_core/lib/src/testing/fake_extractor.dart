import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

/// A stand-in extractor for interface tests. Behaviour comes from the input
/// path, for example `fake:pages=45;failAt=30;delayMs=5`.
class FakeExtractor implements Extractor {
  @override
  Future<ExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    final args = {
      for (final kv in input.path.substring(5).split(';'))
        kv.split('=')[0]: int.parse(kv.split('=')[1]),
    };
    final pages = args['pages'] ?? 1;
    final failAt = args['failAt'];
    final delay = Duration(milliseconds: args['delayMs'] ?? 0);
    final sw = Stopwatch()..start();
    var blocks = <Block>[];
    var chunk = 1;
    try {
      for (var p = 1; p <= pages; p++) {
        await cancel?.checkpoint();
        if (delay > Duration.zero) await Future<void>.delayed(delay);
        if (p == failAt) {
          throw const ExtractionException(
            ExtractionErrors.corrupted,
            'fake failure',
          );
        }
        blocks.add(
          Block(
            id: 'p$p-b1',
            kind: BlockKind.paragraph,
            text: 'Page $p.',
            page: p,
            section: null,
            role: BlockRole.body,
            continues: false,
          ),
        );
        onProgress?.call(ExtractionProgress(p, pages));
        if (p % options.chunkPages == 0 || p == pages) {
          await sink.addChunk(
            TextChunk(
              schemaVersion: '1.0',
              documentId: input.documentId,
              chunk: chunk,
              firstPage: (chunk - 1) * options.chunkPages + 1,
              lastPage: p,
              blocks: blocks,
            ),
          );
          chunk++;
          blocks = [];
        }
      }
    } on ExtractionException {
      await sink.abort();
      rethrow;
    }
    final manifest = Manifest(
      schemaVersion: '1.0',
      documentId: input.documentId,
      fingerprint: 'sha256:${'0' * 64}',
      source: SourceInfo(
        fileName: input.fileName,
        format: SourceFormat.pdf,
        sizeBytes: 0,
      ),
      title: input.fileName,
      language: 'en',
      extractor: const ExtractorInfo(name: 'fake', version: '0.0.0'),
      createdAt: '2026-12-01T00:00:00Z',
      pageKind: PageKind.pdf,
      chunkPages: options.chunkPages,
      totals: Totals(pages: pages, sections: 0, words: pages * 2),
      hasSections: false,
      pages: [
        for (var p = 1; p <= pages; p++)
          PageInfo(n: p, label: null, hasText: true, blockCount: 1),
      ],
      sections: const [],
    );
    await sink.complete(manifest);
    return ExtractionResult(
      manifest,
      ExtractionReport(
        unmappedChars: 0,
        pagesWithoutText: 0,
        likelyScanned: false,
        elapsed: sw.elapsed,
      ),
    );
  }
}

/// Top-level factory, so it can be sent to the worker isolate.
Extractor fakeFactory() => FakeExtractor();

/// Records every sink call in order.
class RecordingSink implements ExtractionSink {
  final events = <String>[];
  final chunks = <TextChunk>[];
  Manifest? manifest;

  @override
  Future<void> addChunk(TextChunk chunk) async {
    events.add('chunk ${chunk.chunk}');
    chunks.add(chunk);
  }

  @override
  Future<void> complete(Manifest manifest) async {
    events.add('complete');
    this.manifest = manifest;
  }

  @override
  Future<void> abort() async => events.add('abort');
}

ExtractionInput fakeInput(String spec, {String name = 'doc.pdf'}) =>
    ExtractionInput(
      path: 'fake:$spec',
      fileName: name,
      documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
    );
