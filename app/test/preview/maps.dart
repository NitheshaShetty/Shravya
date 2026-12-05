// Small made-up maps for preview tests.
import 'package:shravya_contracts/shravya_contracts.dart';

Manifest map({
  PageKind kind = PageKind.pdf,
  int pages = 120,
  int sections = 5,
  String title = 'Q3 Product Spec',
  List<PageInfo>? pageInfos,
  List<Section> sectionList = const [],
  String language = 'en',
}) => Manifest(
  schemaVersion: '1.1',
  documentId: '00000000-0000-4000-8000-000000000001',
  fingerprint: 'sha256:${'0' * 64}',
  source: SourceInfo(
    fileName: '$title.pdf',
    format: SourceFormat.pdf,
    sizeBytes: 1000,
  ),
  title: title,
  language: language,
  extractor: const ExtractorInfo(name: 'test', version: '0.0.0'),
  createdAt: '2026-12-04T00:00:00Z',
  pageKind: kind,
  chunkPages: 20,
  totals: Totals(pages: pages, sections: sections, words: 0),
  hasSections: sections > 0,
  pages:
      pageInfos ??
      [
        for (var p = 1; p <= pages; p++)
          PageInfo(n: p, label: null, hasText: true, blockCount: 1),
      ],
  sections: sectionList,
);
