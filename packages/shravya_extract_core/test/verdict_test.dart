import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

/// ST-07 B1 (page content through ChunkAssembler) and B3 (assess).
void main() {
  group('B1: page content and readable counts', () {
    ChunkAssembler<void> assembler(RecordingSink sink) => ChunkAssembler<void>(
      input: fakeInput('pages=1'),
      options: const ExtractionOptions(validateOutput: true),
      sink: sink,
    );

    PendingBlock<void> blk(String text, [BlockRole role = BlockRole.body]) =>
        PendingBlock<void>(BlockKind.paragraph, text, role: role);

    test('text, picture-only and blank pages', () async {
      final sink = RecordingSink();
      final a = assembler(sink)
        ..addPage(blocks: [blk('Real words here.')])
        ..addPage(blocks: [blk('7', BlockRole.pageNumber)], pictures: true)
        ..addPage(blocks: [blk('8', BlockRole.pageNumber)])
        ..addPage(blocks: [], pictures: true)
        ..addPage(blocks: []);
      await a.flush(end: true);
      expect(
        [for (final p in a.pageInfos) p.content],
        [
          PageContent.text,
          PageContent.pictureOnly,
          PageContent.blank,
          PageContent.pictureOnly,
          PageContent.blank,
        ],
      );
      // hasText keeps its meaning: any block at all.
      expect(
        [for (final p in a.pageInfos) p.hasText],
        [true, true, true, false, false],
      );
      expect(a.readableWords, 3);
      expect(a.readableChars, 'Real words here.'.length);
      expect(sink.chunks.single.schemaVersion, mapSchemaVersion);
    });

    test('a page of references only is text', () async {
      final sink = RecordingSink();
      final a = assembler(sink)
        ..addPage(
          blocks: [blk('Smith, J. (2020). A paper.', BlockRole.reference)],
        );
      await a.flush(end: true);
      expect(a.pageInfos.single.content, PageContent.text);
      expect(a.readableWords, 5);
    });

    test('content follows a role changed while the page was pending', () async {
      final sink = RecordingSink();
      final a = assembler(sink)..addPage(blocks: [blk('Annual Report')]);
      a.lastPending!.blocks.single.role = BlockRole.header;
      await a.flush(end: true);
      expect(a.pageInfos.single.content, PageContent.blank);
      expect(a.readableWords, 0);
    });

    test('content is right on both sides of a chunk edge', () async {
      final sink = RecordingSink();
      final a = assembler(sink);
      for (var p = 1; p <= 22; p++) {
        a.addPage(
          blocks: p == 20 || p == 21 ? [] : [blk('Page $p.')],
          pictures: p == 21,
        );
        await a.flush();
      }
      await a.flush(end: true);
      expect(a.pageInfos[19].content, PageContent.blank);
      expect(a.pageInfos[20].content, PageContent.pictureOnly);
      expect(a.pageInfos[21].content, PageContent.text);
      expect(sink.chunks, hasLength(2));
    });

    test('the report carries the counts', () async {
      final sink = RecordingSink();
      final a = assembler(sink)..addPage(blocks: [blk('One two.')]);
      await a.flush(end: true);
      final r = a.report(unmappedChars: 3, pictures: 2, elapsed: Duration.zero);
      expect(
        (r.readableWords, r.readableChars, r.pictures, r.unmappedChars),
        (2, 8, 2, 3),
      );
    });
  });

  group('B3: assess', () {
    /// A manifest of the given page contents.
    Manifest manifest(SourceFormat format, List<PageContent> pages) => Manifest(
      schemaVersion: mapSchemaVersion,
      documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
      fingerprint: 'sha256:${'0' * 64}',
      source: SourceInfo(fileName: 'x', format: format, sizeBytes: 1),
      title: 'x',
      language: 'en',
      pageKind: format == SourceFormat.pdf
          ? PageKind.pdf
          : PageKind.approximate,
      createdAt: '2026-12-03T00:00:00Z',
      extractor: const ExtractorInfo(name: 'test', version: '0'),
      chunkPages: 20,
      totals: Totals(pages: pages.length, sections: 0, words: 0),
      hasSections: false,
      pages: [
        for (var i = 0; i < pages.length; i++)
          PageInfo(
            n: i + 1,
            label: null,
            hasText: pages[i] == PageContent.text,
            blockCount: pages[i] == PageContent.text ? 1 : 0,
            content: pages[i],
          ),
      ],
      sections: const [],
    );

    ExtractionReport report({
      int words = 100,
      int chars = 600,
      int unmapped = 0,
      int pictures = 0,
    }) => ExtractionReport(
      unmappedChars: unmapped,
      pagesWithoutText: 0,
      elapsed: Duration.zero,
      readableWords: words,
      readableChars: chars,
      pictures: pictures,
    );

    const t = PageContent.text, pic = PageContent.pictureOnly;
    const bl = PageContent.blank;
    List<PageContent> pages(int text, int picture, int blank) => [
      ...List.filled(text, t),
      ...List.filled(picture, pic),
      ...List.filled(blank, bl),
    ];

    VerdictKind kind(
      SourceFormat f,
      List<PageContent> p, [
      ExtractionReport? r,
    ]) => assess(manifest(f, p), r ?? report()).kind;

    test('no readable words and no pictures: empty', () {
      expect(
        kind(SourceFormat.txt, [bl], report(words: 0, chars: 0)),
        VerdictKind.empty,
      );
      expect(
        kind(SourceFormat.pdf, pages(0, 0, 3), report(words: 0, chars: 0)),
        VerdictKind.empty,
      );
    });

    test('no readable words but pictures: scanned', () {
      expect(
        kind(SourceFormat.pdf, pages(0, 1, 9), report(words: 0, chars: 0)),
        VerdictKind.scanned,
      );
      expect(
        kind(SourceFormat.docx, [bl], report(words: 0, chars: 0, pictures: 2)),
        VerdictKind.scanned,
      );
    });

    test('PDF: 80% of pages picture-only is scanned, 79% is readable', () {
      expect(kind(SourceFormat.pdf, pages(20, 80, 0)), VerdictKind.scanned);
      final v = assess(manifest(SourceFormat.pdf, pages(21, 79, 0)), report());
      expect(v.kind, VerdictKind.readable);
      expect(v.pictureOnlyPages, hasLength(79));
      expect(v.pictureOnlyPages.first, 22);
    });

    test('PDF: mostly blank pages is not scanned', () {
      expect(kind(SourceFormat.pdf, pages(1, 2, 7)), VerdictKind.readable);
    });

    test('scanned keeps the count of text pages (to offer them, Q1)', () {
      final v = assess(manifest(SourceFormat.pdf, pages(3, 17, 0)), report());
      expect((v.kind, v.textPages), (VerdictKind.scanned, 3));
    });

    test('DOCX: pictures and 19 words is scanned, 20 is readable', () {
      expect(
        kind(SourceFormat.docx, [t], report(words: 19, pictures: 1)),
        VerdictKind.scanned,
      );
      expect(
        kind(SourceFormat.docx, [t], report(words: 20, pictures: 1)),
        VerdictKind.readable,
      );
      expect(
        kind(SourceFormat.docx, [t], report(words: 5)),
        VerdictKind.readable,
      );
    });

    test('PDF: unmapped over 20% is unreadable text, 20% is not', () {
      expect(
        kind(SourceFormat.pdf, [t], report(chars: 400, unmapped: 101)),
        VerdictKind.unreadableText,
      );
      expect(
        kind(SourceFormat.pdf, [t], report(chars: 400, unmapped: 100)),
        VerdictKind.readable,
      );
      // Fewer than 50 unmapped characters never count.
      expect(
        kind(SourceFormat.pdf, [t], report(chars: 40, unmapped: 49)),
        VerdictKind.readable,
      );
      // Checked first: a PDF whose letters were all dropped looks empty.
      expect(
        kind(SourceFormat.pdf, [bl], report(words: 0, chars: 0, unmapped: 900)),
        VerdictKind.unreadableText,
      );
      // Not for DOCX.
      expect(
        kind(SourceFormat.docx, [t], report(chars: 100, unmapped: 900)),
        VerdictKind.readable,
      );
    });

    test('readable lists picture-only and blank pages apart', () {
      final v = assess(
        manifest(SourceFormat.pdf, [t, pic, t, bl, t]),
        report(),
      );
      expect(v.kind, VerdictKind.readable);
      expect(v.pictureOnlyPages, [2]);
      expect(v.blankPages, [4]);
      expect(v.textPages, 3);
    });

    test('a 1.0 map without content: any block counts as text', () {
      final m = manifest(SourceFormat.pdf, [t, bl]);
      final old = Manifest.fromJson(
        m.toJson()
          ..['pages'] = [
            for (final p in m.pages) (p.toJson()..remove('content')),
          ],
      );
      final v = assess(old, report());
      expect((v.kind, v.textPages), (VerdictKind.readable, 1));
      expect(v.blankPages, [2]);
    });
  });
}
