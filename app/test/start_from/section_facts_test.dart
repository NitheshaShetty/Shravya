// Section end pages, the section of a page and the short list (ST-11 A3).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/start_from/section_facts.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/maps.dart';

Section sec(String id, int page, {int b = 1, int level = 1, String? parent}) =>
    Section(
      id: id,
      title: id,
      level: level,
      parent: parent,
      startBlock: 'p$page-b$b',
      startPage: page,
    );

Manifest withSections(List<Section> list, {int pages = 120}) =>
    map(pages: pages, sections: list.length, sectionList: list);

/// Text where page [page] holds blocks b1.. with the given roles.
ChunkSource textWith(Manifest m, Map<int, List<BlockRole>> pages) =>
    InMemoryChunkSource(m, [
      for (var c = 1; (c - 1) * 20 < m.totals.pages; c++)
        TextChunk(
          schemaVersion: '1.1',
          documentId: m.documentId,
          chunk: c,
          firstPage: (c - 1) * 20 + 1,
          lastPage: (c * 20).clamp(1, m.totals.pages),
          blocks: [
            for (final e in pages.entries)
              if ((e.key - 1) ~/ 20 + 1 == c)
                for (var i = 0; i < e.value.length; i++)
                  Block(
                    id: 'p${e.key}-b${i + 1}',
                    kind: BlockKind.paragraph,
                    text: 'x',
                    page: e.key,
                    section: null,
                    role: e.value[i],
                    continues: false,
                  ),
          ],
        ),
    ]);

Future<int> endOf(Manifest m, int i, [Map<int, List<BlockRole>>? text]) =>
    sectionEndPage(m, textWith(m, text ?? const {}), m.sections[i]);

const body = BlockRole.body;
const header = BlockRole.header;

void main() {
  group('sectionEndPage', () {
    test(
      'a next section at a page top ends this one on the page before',
      () async {
        final m = withSections([sec('a', 1), sec('b', 9), sec('c', 42)]);
        expect(await endOf(m, 0), 8);
        expect(await endOf(m, 1), 41);
      },
    );

    test('spoken text before the next section shares that page', () async {
      final m = withSections([sec('a', 1), sec('b', 9, b: 3)]);
      expect(
        await endOf(m, 0, {
          9: [header, body, body],
        }),
        9,
      );
    });

    test('only a running header before it: the page before', () async {
      final m = withSections([sec('a', 1), sec('b', 9, b: 2)]);
      expect(
        await endOf(m, 0, {
          9: [header, body],
        }),
        8,
      );
    });

    test('the last section ends with the document', () async {
      final m = withSections([sec('a', 1), sec('b', 104)]);
      expect(await endOf(m, 1), 120);
    });

    test('sub-sections are inside their parent', () async {
      final m = withSections([
        sec('a', 1),
        sec('a1', 3, level: 2, parent: 'a'),
        sec('a1x', 5, level: 3, parent: 'a1'),
        sec('a2', 7, level: 2, parent: 'a'),
        sec('b', 9),
      ]);
      expect(await endOf(m, 0), 8); // a: to b.
      expect(await endOf(m, 1), 6); // a1: to a2.
      expect(await endOf(m, 2), 6); // a1x: to a2.
      expect(await endOf(m, 3), 8); // a2: to b.
      expect(nextSection(m, m.sections[1])!.id, 'a2');
      expect(nextSection(m, m.sections[4]), isNull);
    });

    test('a one-page section, and two sections on one page', () async {
      final m = withSections([
        sec('a', 4),
        sec('b', 5),
        sec('c', 5, b: 2),
        sec('d', 6),
      ]);
      final text = {
        5: [body, body],
      };
      expect(await endOf(m, 0, text), 4);
      expect(await endOf(m, 1, text), 5);
      expect(await endOf(m, 2, text), 5);
    });
  });

  test('sectionAt', () {
    final m = withSections([sec('a', 3), sec('b', 9), sec('c', 9, b: 2)]);
    expect(sectionAt(m, 1), isNull);
    expect(sectionAt(m, 3)!.id, 'a');
    expect(sectionAt(m, 8)!.id, 'a');
    expect(sectionAt(m, 9)!.id, 'c');
    expect(sectionAt(m, 120)!.id, 'c');
    expect(sectionAt(withSections([]), 5), isNull);
  });

  group('shortList', () {
    final m = withSections([for (var i = 1; i <= 12; i++) sec('s$i', i * 9)]);
    List<String> ids(List<Section> l) => [for (final s in l) s.id];

    test('starts at the chosen section', () {
      expect(ids(shortList(m, 's4')), ['s4', 's5', 's6', 's7', 's8']);
      expect(ids(shortList(m, null)), ['s1', 's2', 's3', 's4', 's5']);
      expect(ids(shortList(m, 'nope')), ['s1', 's2', 's3', 's4', 's5']);
    });

    test('near the end, earlier sections fill the list', () {
      expect(ids(shortList(m, 's11')), ['s8', 's9', 's10', 's11', 's12']);
    });

    test('short documents show all sections', () {
      final few = withSections([sec('a', 1), sec('b', 2)]);
      expect(ids(shortList(few, 'b')), ['a', 'b']);
      expect(shortList(withSections([]), null), isEmpty);
    });
  });
}
