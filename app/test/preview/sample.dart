// A made-up document for preview screen tests, held in memory.
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'maps.dart';

const sampleInfo = ImportInfo(
  name: 'Q3 Product Spec.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'sample',
);

Block block(
  int page,
  int n,
  String text, {
  BlockKind kind = BlockKind.paragraph,
  BlockRole role = BlockRole.body,
  String? section = 's1',
}) => Block(
  id: 'p$page-b$n',
  kind: kind,
  text: text,
  page: page,
  section: section,
  role: role,
  continues: false,
);

/// The words of a filler paragraph number [n].
String filler(int n) =>
    'Paragraph $n of the sample text. It talks about the product plan, the '
    'people who use it and what changes in the third quarter of the year.';

/// Page 1: a heading, a paragraph, a list item, a table row, a caption,
/// with a header and a page number. Page 2: no text. Pages 3 to [pages]:
/// a running header, three paragraphs and a page number.
List<Block> sampleBlocks(int pages) => [
  block(1, 1, 'Q3 Product Spec', role: BlockRole.header),
  block(1, 2, 'Overview', kind: BlockKind.heading),
  block(1, 3, 'This spec covers the plan for the third quarter.'),
  block(1, 4, 'Faster import of long files', kind: BlockKind.listItem),
  block(1, 5, 'Import | 2 s | 1 s', kind: BlockKind.tableRow),
  block(1, 6, 'Figure 1: the import flow', kind: BlockKind.caption),
  block(1, 7, '1', role: BlockRole.pageNumber),
  for (var p = 3; p <= pages; p++) ...[
    block(p, 1, 'Q3 Product Spec', role: BlockRole.header, section: secOf(p)),
    for (var n = 2; n <= 4; n++)
      block(p, n, filler(p * 10 + n), section: secOf(p)),
    block(p, 5, '$p', role: BlockRole.footer, section: secOf(p)),
  ],
];

/// The sample's sections (ST-11): five, starting at pages 1, 3, 6, 9, 11.
const sampleSections = [
  (id: 's1', title: '1. Overview', page: 1, block: 'p1-b2'),
  (id: 's2', title: '2. Market', page: 3, block: 'p3-b2'),
  (id: 's3', title: '3. Pricing', page: 6, block: 'p6-b2'),
  (id: 's4', title: '4. Roadmap', page: 9, block: 'p9-b2'),
  (id: 's5', title: '5. Appendix', page: 11, block: 'p11-b2'),
];

/// The section a sample page is in.
String secOf(int page) => sampleSections.lastWhere((s) => s.page <= page).id;

PreviewDocument sampleDoc({
  int pages = 12,
  PageKind kind = PageKind.pdf,
  bool sections = true,
  String language = 'en',
}) {
  final blocks = sampleBlocks(pages);
  final perPage = <int, int>{};
  for (final b in blocks) {
    perPage[b.page] = (perPage[b.page] ?? 0) + 1;
  }
  final m = map(
    pages: pages,
    language: language,
    kind: kind,
    sections: sections ? sampleSections.length : 0,
    sectionList: [
      if (sections)
        for (final x in sampleSections)
          if (x.page <= pages)
            Section(
              id: x.id,
              title: x.title,
              level: 1,
              parent: null,
              startBlock: x.block,
              startPage: x.page,
            ),
    ],
    pageInfos: [
      for (var p = 1; p <= pages; p++)
        PageInfo(
          n: p,
          label: null,
          hasText: perPage.containsKey(p),
          blockCount: perPage[p] ?? 0,
        ),
    ],
  );
  return PreviewDocument.memory(m, [
    for (var c = 1; (c - 1) * 20 < pages; c++)
      TextChunk(
        schemaVersion: '1.1',
        documentId: m.documentId,
        chunk: c,
        firstPage: (c - 1) * 20 + 1,
        lastPage: (c * 20).clamp(1, pages),
        blocks: [
          for (final b in blocks)
            if ((b.page - 1) ~/ 20 + 1 == c) b,
        ],
      ),
  ]);
}

ImportReady sampleReady({bool note = true}) => ImportReady(
  sampleInfo,
  12,
  5,
  note
      ? ImportMessage.verdict(
          const ExtractionVerdict(VerdictKind.readable, pictureOnlyPages: [2]),
        )
      : null,
  28500,
);
