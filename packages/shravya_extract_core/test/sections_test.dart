import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_core/testing.dart';
import 'package:test/test.dart';

void main() {
  group('A2: SectionTracker', () {
    test('nested levels 1-2-3-2-1, with parents and block sections', () {
      final t = SectionTracker();
      expect(t.onBlock('p1-b1', 1, null), isNull); // before the first section
      expect(t.onBlock('p1-b2', 1, const SectionStart('One', 1)), 's1');
      expect(t.onBlock('p1-b3', 1, null), 's1');
      expect(t.onBlock('p2-b1', 2, const SectionStart('1.1', 2)), 's2');
      expect(t.onBlock('p2-b2', 2, const SectionStart('1.1.1', 3)), 's3');
      expect(t.onBlock('p2-b3', 2, null), 's3');
      expect(t.onBlock('p3-b1', 3, const SectionStart('1.2', 2)), 's4');
      expect(t.onBlock('p4-b1', 4, const SectionStart('Two', 1)), 's5');
      final s = t.sections;
      expect([for (final x in s) x.level], [1, 2, 3, 2, 1]);
      expect([for (final x in s) x.parent], [null, 's1', 's2', 's1', null]);
      expect(
        [for (final x in s) x.startBlock],
        [
          'p1-b2', 'p2-b1', 'p2-b2', 'p3-b1', 'p4-b1', //
        ],
      );
      expect([for (final x in s) x.startPage], [1, 2, 2, 3, 4]);
    });

    test('a jump from level 1 to 3 becomes level 2', () {
      final t = SectionTracker()
        ..onBlock('a', 1, const SectionStart('One', 1))
        ..onBlock('b', 1, const SectionStart('Deep', 3));
      expect(t.sections.last.level, 2);
      expect(t.sections.last.parent, 's1');
    });

    test('an outline mark keeps its exact level', () {
      final t = SectionTracker()
        ..onBlock('a', 1, const SectionStart('Part Four', 1))
        ..onBlock(
          'b',
          1,
          const SectionStart('Figuring Your Tax', 3, exactLevel: true),
        );
      expect(t.sections.last.level, 3);
      expect(t.sections.last.parent, 's1');
    });

    test('a first section at level 2 becomes level 1', () {
      final t = SectionTracker()..onBlock('a', 1, const SectionStart('X', 2));
      expect(t.sections.single.level, 1);
    });

    test('a long title is cut on a word boundary with an ellipsis', () {
      final long = List.filled(40, 'word').join(' '); // 199 characters
      final t = SectionTracker()..onBlock('a', 1, SectionStart(long, 1));
      final title = t.sections.single.title;
      expect(title.length, lessThanOrEqualTo(maxSectionTitle));
      expect(title, endsWith('word…'));
      expect(cutTitle('  Short   title '), 'Short title');
    });

    test('an empty title is not a section', () {
      final t = SectionTracker();
      expect(t.onBlock('a', 1, const SectionStart('  ', 1)), isNull);
      expect(t.sections, isEmpty);
    });
  });

  group('A2: sections through ChunkAssembler', () {
    test('a section across a chunk boundary; manifest validates', () async {
      final sink = RecordingSink();
      final run = ChunkAssembler<void>(
        input: const ExtractionInput(
          path: 'x',
          fileName: 'x.txt',
          documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
        ),
        options: const ExtractionOptions(chunkPages: 2),
        sink: sink,
      );
      for (var p = 1; p <= 5; p++) {
        run.addPage(
          blocks: [
            PendingBlock(
              p == 1 || p == 4 ? BlockKind.heading : BlockKind.paragraph,
              'Text on page $p.',
              startsSection: p == 1 || p == 4
                  ? SectionStart('Part $p', 1)
                  : null,
            ),
          ],
        );
        await run.flush();
      }
      await run.flush(end: true);
      final sections = [
        for (final c in sink.chunks)
          for (final b in c.blocks) b.section,
      ];
      expect(sections, ['s1', 's1', 's1', 's2', 's2']);
      expect(run.sections.map((s) => s.startPage), [1, 4]);
    });
  });

  group('ST-06 A1, A2: roles through ChunkAssembler', () {
    /// One page per block; [marks] gives each block's section mark.
    Future<List<Block>> send(
      List<(String, SectionStart?, BlockRole)> blocks,
    ) async {
      final sink = RecordingSink();
      final run = ChunkAssembler<void>(
        input: const ExtractionInput(
          path: 'x',
          fileName: 'x.pdf',
          documentId: '3a7b9c1d-2e4f-4a6b-8c0d-1e2f3a4b5c6d',
        ),
        options: const ExtractionOptions(),
        sink: sink,
      );
      run.addPage(
        blocks: [
          for (final (text, mark, role) in blocks)
            PendingBlock(
              mark == null ? BlockKind.paragraph : BlockKind.heading,
              text,
              startsSection: mark,
              role: role,
            ),
        ],
      );
      await run.flush(end: true);
      return [for (final c in sink.chunks) ...c.blocks];
    }

    test('A1: a flagged block keeps its text and role, and starts no '
        'section even when marked', () async {
      final b = await send([
        (
          'Annual Report 2024',
          const SectionStart('Annual Report 2024', 1),
          BlockRole.header,
        ),
        ('Body text.', null, BlockRole.body),
        ('12', null, BlockRole.pageNumber),
      ]);
      expect(
        [for (final x in b) (x.text, x.role, x.section)],
        [
          ('Annual Report 2024', BlockRole.header, null),
          ('Body text.', BlockRole.body, null),
          ('12', BlockRole.pageNumber, null),
        ],
      );
    });

    test(
      'A2: a references section marks its body blocks, not its heading',
      () async {
        final b = await send([
          (
            '6 Conclusion',
            const SectionStart('6 Conclusion', 1),
            BlockRole.body,
          ),
          ('We conclude.', null, BlockRole.body),
          (
            '7 References',
            const SectionStart('7 References', 1),
            BlockRole.body,
          ),
          ('Smith, J. 2020. A paper.', null, BlockRole.body),
          (
            'Sub part',
            const SectionStart('Further reading', 2),
            BlockRole.body,
          ),
          ('Jones, K. 2021. Another.', null, BlockRole.body),
          ('A Appendix', const SectionStart('A Appendix', 1), BlockRole.body),
          ('Appendix text.', null, BlockRole.body),
        ]);
        expect(
          [for (final x in b) x.role],
          [
            BlockRole.body,
            BlockRole.body,
            BlockRole.body, // the heading itself
            BlockRole.reference,
            BlockRole.body, // a sub-section heading stays body
            BlockRole.reference, // still inside References
            BlockRole.body,
            BlockRole.body,
          ],
        );
      },
    );

    test('A2: references titles', () {
      for (final t in [
        'References',
        'REFERENCES',
        '7 References',
        'Bibliography',
        'Works Cited',
        'Literature cited',
        'IV. References',
      ]) {
        expect(isReferencesTitle(t), isTrue, reason: t);
      }
      for (final t in [
        'References and notes on method',
        'Referencing',
        'Introduction',
      ]) {
        expect(isReferencesTitle(t), isFalse, reason: t);
      }
    });
  });

  group('A3: sectionNumbering', () {
    const cases = <String, int?>{
      '2 Related Work': 1,
      '2. Methods': 1,
      '2) Results': 1,
      '2.1 Data': 2,
      '2.1. Data': 2,
      '3.4.2 Small detail': 3,
      '1.2.3.4 Very deep': 3,
      'Chapter 4': 1,
      'CHAPTER IV': 1,
      'Chapter 12 The End': 1,
      'Part II': 1,
      'Book 3': 1,
      'Appendix A': 1,
      'Appendix B Data tables': 1,
      'Section 2': 1,
      'IV. Results': 1,
      'अध्याय ४': 1,
      '२.१ परिचय': 2,
      '१ प्रस्तावना': 1,
      '2 apples': null,
      'In 2024 we grew': null,
      '2024 Annual Report': null,
      'Chapters are long': null,
      'Introduction': null,
      '': null,
      'Partly cloudy': null,
      'A.2 Pre-training Procedure': 2,
      'B.1.3 Detail': 3,
      'A Study of Things': null,
    };
    for (final MapEntry(key: title, value: want) in cases.entries) {
      test('"$title" is ${want ?? 'not numbered'}', () {
        expect(sectionNumbering(title), want);
      });
    }
  });

  group('A3: isChapterLine (TXT)', () {
    const cases = <String, bool>{
      'CHAPTER I.': true,
      'Chapter 12 The End': true,
      'Chapter XLII': true,
      'CHAPTER XXXVIII.': true,
      'CHAPTER LXXXVIII': true,
      'PART 2': true,
      'अध्याय ४': true,
      'PART TWO': false,
      'Chapters are long.': false,
      'Part of the plan was simple.': false,
      'CHAPTER 56. Of the Less Erroneous Pictures of Whales, and the True Pictures of Whaling Scenes.':
          true,
      'Chapter 1 and then a much longer line of ordinary text that goes on and on well past the limit of twenty words':
          false,
      'chapter 1': false,
    };
    for (final MapEntry(key: line, value: want) in cases.entries) {
      test('"$line": $want', () => expect(isChapterLine(line), want));
    }
  });
}
