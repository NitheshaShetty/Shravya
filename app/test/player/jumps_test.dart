// The text walker, 15-second skips and section moves (ST-14 tasks A1 to A3,
// spec 4.7 and 4.8).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/player/jumps.dart';
import 'package:shravya/src/player/text_walker.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../reading/chunk_feed_test.dart' show CountingSource;
import '../reading/speech_chunk_test.dart' show b;

/// A sentence of exactly 50 characters, ending ". " (the block's last one
/// ends "." and a space-free end is padded to 50 too).
String s50(String tag) {
  final head = 'Sentence $tag ';
  return '$head${'x' * (48 - head.length)}. ';
}

/// A block of [n] 50-character sentences.
String para(String tag, [int n = 4]) =>
    [for (var i = 0; i < n; i++) s50('$tag$i')].join();

/// Pages 1 to 6: two blocks of four sentences (400 characters a page),
/// page 3 with nothing spoken (a header only), page 5 empty.
CountingSource sample() => CountingSource({
  for (final p in [1, 2, 4, 6])
    p: [
      b('p$p-b1', para('p${p}a'), section: 's$p'),
      b('p$p-b2', para('p${p}b')),
    ],
  3: [b('p3-b1', 'Running header', role: BlockRole.header)],
  5: const [],
});

TextWalker walker([CountingSource? s]) => TextWalker(s ?? sample(), 6);

Section sec(String id, String block, {int level = 1}) => Section(
  id: id,
  title: id,
  level: level,
  parent: null,
  startBlock: block,
  startPage: pageOfBlockId(block)!,
);

String at(Stop? s) => s == null ? 'end' : '${s.block}:${s.offset}';

void main() {
  group('A1 the walker', () {
    test(
      'stops are the sentence starts, with their place on the page',
      () async {
        final p = await walker().page(1);
        expect(p.length, 400);
        expect(p.stops.map((s) => '${s.block}:${s.offset}@${s.at}'), [
          'p1-b1:0@0',
          'p1-b1:50@50',
          'p1-b1:100@100',
          'p1-b1:150@150',
          'p1-b2:0@200',
          'p1-b2:50@250',
          'p1-b2:100@300',
          'p1-b2:150@350',
        ]);
      },
    );

    test('pages with nothing spoken have no stops', () async {
      final w = walker();
      expect((await w.page(3)).stops, isEmpty);
      expect((await w.page(5)).stops, isEmpty);
      expect((await w.page(3)).length, 0);
    });

    test('a long sentence gives its cut points as stops', () async {
      final long = '${'word ' * 120}end.';
      final w = walker(
        CountingSource({
          1: [b('p1-b1', long)],
        }),
      );
      final stops = (await w.page(1)).stops;
      expect(stops.length, greaterThan(1));
      expect(stops.first.offset, 0);
      for (final s in stops.skip(1)) {
        expect(long[s.offset - 1], ' ');
      }
    });

    test('firstStopFrom passes blocks with nothing spoken', () async {
      final w = walker();
      expect(at(await w.firstStopFrom('p3-b1')), 'p4-b1:0');
      expect(at(await w.firstStopFrom('p2-b2')), 'p2-b2:0');
      expect(await w.firstStopFrom('p6-b9'), isNull);
    });

    test('edges for each scope kind', () {
      final r = ResolvedScope(
        start: Position(
          documentId: 'doc',
          fingerprint: 'f',
          block: 'p2-b1',
          offset: 0,
          page: 2,
          section: 's2',
          updatedAt: '2026-01-01T00:00:00Z',
        ),
        endBlock: 'p4-b2',
        skippedPages: const [],
        containingSection: null,
      );
      for (final (scope, start, end) in [
        (const SectionOnlyScope('s2'), 'p2-b1', 'p4-b2'),
        (const PageRangeScope(2, 4), 'p2-b1', 'p4-b2'),
        (const StartFromScope(PageTarget(2)), null, 'p4-b2'),
        (const WholeScope(), null, 'p4-b2'),
      ]) {
        final e = ScopeEdges.of(scope, r);
        expect((e.startBlock, e.endBlock), (start, end), reason: '$scope');
      }
      expect(ScopeEdges.of(null, null).startBlock, isNull);
    });
  });

  group('A2 15 seconds', () {
    test('the distance follows the speed', () {
      expect(charsFor(skipSeconds, 1), 225);
      expect(charsFor(skipSeconds, 2), 450);
      expect(charsFor(skipSeconds, 0.5), 113);
      expect(charsFor(restartSeconds, 1), 45);
    });

    test('forward lands on the first stop at or after the point', () async {
      final t = await skipTarget(
        walker(),
        block: 'p1-b1',
        offset: 0,
        chars: 225,
        back: false,
      );
      expect(at(t), 'p1-b2:50');
    });

    test('forward counts from the position, not the sentence', () async {
      final t = await skipTarget(
        walker(),
        block: 'p1-b1',
        offset: 30,
        chars: 225,
        back: false,
      );
      expect(at(t), 'p1-b2:100');
    });

    test('back lands on the start of the sentence that holds the point', () async {
      // From p2-b1:100, 225 back is page 1 at 275: its sentence starts at 250.
      final t = await skipTarget(
        walker(),
        block: 'p2-b1',
        offset: 120,
        chars: 225,
        back: true,
      );
      expect(at(t), 'p1-b2:50');
    });

    test('at 2x and 0.5x', () async {
      final w = walker();
      Future<String> go(double speed, bool back) async => at(
        await skipTarget(
          w,
          block: 'p2-b1',
          offset: 100,
          chars: charsFor(skipSeconds, speed),
          back: back,
        ),
      );
      expect(await go(2, false), 'p4-b1:150'); // 100 + 450: 300 on p2, p3 empty
      expect(await go(0.5, false), 'p2-b2:50'); // 100 + 113 = 213 → 250
      expect(await go(2, true), 'p1-b1:50'); // 100 - 450 → 50 on p1
      expect(await go(0.5, true), 'p1-b2:150'); // 100 - 113 → 387 → 350
    });

    test('at least one sentence, both ways', () async {
      final w = walker();
      expect(
        at(
          await skipTarget(w, block: 'p1-b2', offset: 60, chars: 1, back: true),
        ),
        'p1-b2:0',
      );
      expect(
        at(
          await skipTarget(
            w,
            block: 'p1-b2',
            offset: 60,
            chars: 1,
            back: false,
          ),
        ),
        'p1-b2:100',
      );
    });

    test('pages with nothing spoken are not counted', () async {
      // From p4-b1:0 back 225: page 3 has nothing; page 2 at 400 - 225 = 175,
      // in the sentence that starts at 150 (p2-b1:150).
      final w = walker();
      expect(
        at(
          await skipTarget(
            w,
            block: 'p4-b1',
            offset: 0,
            chars: 225,
            back: true,
          ),
        ),
        'p2-b1:150',
      );
      // From p2-b2:150 forward 300: 250 is left on page 2... then page 4.
      expect(
        at(
          await skipTarget(
            w,
            block: 'p2-b2',
            offset: 150,
            chars: 300,
            back: false,
          ),
        ),
        'p4-b2:50',
      );
    });

    test('the edges', () async {
      final w = walker();
      const edges = ScopeEdges(startBlock: 'p2-b1', endBlock: 'p2-b2');
      // Back past the start edge: the start edge.
      expect(
        at(
          await skipTarget(
            w,
            block: 'p2-b1',
            offset: 120,
            chars: 225,
            back: true,
            edges: edges,
          ),
        ),
        'p2-b1:0',
      );
      // At the start edge already: the same sentence again.
      expect(
        at(
          await skipTarget(
            w,
            block: 'p2-b1',
            offset: 10,
            chars: 225,
            back: true,
            edges: edges,
          ),
        ),
        'p2-b1:0',
      );
      // Forward past the end edge: the end.
      expect(
        await skipTarget(
          w,
          block: 'p2-b2',
          offset: 60,
          chars: 225,
          back: false,
          edges: edges,
        ),
        isNull,
      );
      // The document's own ends.
      expect(
        at(
          await skipTarget(
            w,
            block: 'p1-b1',
            offset: 70,
            chars: 225,
            back: true,
          ),
        ),
        'p1-b1:0',
      );
      expect(
        await skipTarget(
          w,
          block: 'p6-b2',
          offset: 60,
          chars: 225,
          back: false,
        ),
        isNull,
      );
    });

    test('a scope of one sentence starts it again or finishes', () async {
      final w = walker(
        CountingSource({
          1: [b('p1-b1', 'Only one.')],
        }),
      );
      const edges = ScopeEdges(startBlock: 'p1-b1', endBlock: 'p1-b1');
      expect(
        at(
          await skipTarget(
            w,
            block: 'p1-b1',
            offset: 3,
            chars: 225,
            back: true,
            edges: edges,
          ),
        ),
        'p1-b1:0',
      );
      expect(
        await skipTarget(
          w,
          block: 'p1-b1',
          offset: 3,
          chars: 225,
          back: false,
          edges: edges,
        ),
        isNull,
      );
    });
  });

  group('A3 sections', () {
    final map = [
      sec('s1', 'p1-b1'),
      sec('s2', 'p2-b1'),
      sec('s2.1', 'p2-b2', level: 2),
      sec('s4', 'p4-b1'),
      sec('s6', 'p6-b1'),
    ];
    Future<String> go(
      String block,
      int offset, {
      required bool next,
      ScopeEdges edges = const ScopeEdges(),
      List<Section>? m,
    }) async => at(
      await sectionTarget(
        walker(),
        m ?? map,
        block: block,
        offset: offset,
        next: next,
        restartChars: 45,
        edges: edges,
      ),
    );

    test('next goes along the list, sub-sections included', () async {
      expect(await go('p1-b1', 70, next: true), 'p2-b1:0');
      expect(await go('p2-b1', 0, next: true), 'p2-b2:0');
      expect(await go('p2-b2', 100, next: true), 'p4-b1:0');
    });

    test('next is off in the last section', () async {
      expect(await go('p6-b2', 10, next: true), 'end');
    });

    test('previous starts this section again after 3 seconds', () async {
      expect(await go('p4-b1', 50, next: false), 'p4-b1:0');
      // Over a page: from p2-b2 (s2.1) 46 characters in.
      expect(await go('p2-b2', 46, next: false), 'p2-b2:0');
    });

    test('previous goes to the section before within 3 seconds', () async {
      expect(await go('p4-b1', 40, next: false), 'p2-b2:0');
      expect(await go('p2-b1', 0, next: false), 'p1-b1:0');
    });

    test('previous is off at the start of the first section', () async {
      expect(await go('p1-b1', 20, next: false), 'end');
      expect(await go('p1-b1', 100, next: false), 'p1-b1:0');
    });

    test('no sections: both off', () async {
      const none = <Section>[];
      expect(await go('p2-b1', 100, next: true, m: none), 'end');
      expect(await go('p2-b1', 100, next: false, m: none), 'end');
    });

    test('a section starting mid-page lands on its first block', () async {
      final m = [sec('a', 'p1-b1'), sec('b', 'p1-b2')];
      expect(await go('p1-b1', 0, next: true, m: m), 'p1-b2:0');
    });

    test('a section starting on a page with nothing spoken', () async {
      final m = [sec('a', 'p1-b1'), sec('b', 'p3-b1')];
      expect(await go('p2-b1', 0, next: true, m: m), 'p4-b1:0');
    });

    test('the edges', () async {
      // A page range 2 to 4.
      const edges = ScopeEdges(startBlock: 'p2-b1', endBlock: 'p4-b2');
      expect(await go('p4-b1', 10, next: true, edges: edges), 'end');
      expect(await go('p2-b1', 10, next: false, edges: edges), 'end');
      expect(await go('p2-b1', 100, next: false, edges: edges), 'p2-b1:0');
      // A range starting mid-section: Previous goes to the edge, not before.
      const mid = ScopeEdges(startBlock: 'p2-b2', endBlock: 'p4-b2');
      expect(await go('p2-b2', 100, next: false, edges: mid), 'p2-b2:0');
      expect(await go('p2-b2', 20, next: false, edges: mid), 'end');
    });
  });
}
