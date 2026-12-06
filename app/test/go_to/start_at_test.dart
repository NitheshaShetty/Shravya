// ST-18 D3: `goTo.startAt`, the Library's "Resume from…" a section or a
// page (plan 3.6): from a saved place it is a Go to, with Return offered
// and the saved place kept until the window closes.
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/sample.dart';
import 'go_to_test.dart' show Bench, settle, span, wait;

SavedPlace savedOn(
  int page, {
  bool finished = false,
  Scope scope = const WholeScope(),
}) {
  final m = sampleDoc().map;
  return SavedPlace(
    Position(
      documentId: m.documentId,
      fingerprint: m.fingerprint,
      block: 'p$page-b2',
      offset: 0,
      page: page,
      section: secOf(page),
      updatedAt: '2026-12-06T00:00:00Z',
    ),
    scope,
    finished: finished,
  );
}

void main() {
  late Bench b;
  tearDown(() => b.c.dispose());

  Future<void> startAt(GoToTarget t) async {
    await b.goTo.startAt(t);
    await settle();
    await b.speaks();
  }

  group('from a saved place (idle)', () {
    setUp(
      () => b = Bench(
        const [],
        KeptDocument(
          sampleReady(),
          place: savedOn(9, scope: const PageRangeScope(8, 10)),
        ),
      ),
    );

    test('a section: reads there; Return offered to the saved place', () async {
      expect(b.state.status, ReadingStatus.idle);
      await startAt(const SectionGoTo('s3'));
      expect(b.state.status, ReadingStatus.playing);
      expect(b.state.position!.block, 'p6-b2');
      expect(b.window.open, isTrue);
      expect(b.window.from!.block, 'p9-b2');
      // The saved place (what ST-17 saves) stays until the window closes.
      expect(b.resume!.block, 'p9-b2');
    });

    test('a page: its first text; reads to the end of the document', () async {
      await startAt(const PageGoTo(4));
      expect(b.state.position!.page, 4);
      expect(
        b.state.scope!.toJson(),
        const StartFromScope(PageTarget(4)).toJson(),
      );
      expect(b.window.from!.page, 9);
    });

    test('Return: back to the saved place, with its scope', () async {
      await startAt(const PageGoTo(4));
      await b.goTo.returnTo();
      await settle();
      await b.speaks();
      expect(b.state.position!.block, 'p9-b2');
      expect(b.state.scope!.toJson(), const PageRangeScope(8, 10).toJson());
      expect(b.window.open, isFalse);
    });

    test('kept listening: the window closes, the place moves', () async {
      await startAt(const PageGoTo(4));
      await wait(span * 2);
      expect(b.window.open, isFalse);
      expect(b.resume!.page, 4);
    });
  });

  test('never played: reads there, nothing to return to', () async {
    b = Bench();
    await startAt(const SectionGoTo('s3'));
    expect(b.state.position!.block, 'p6-b2');
    expect(b.window.open, isFalse);
  });

  test('finished: reads there, nothing to return to', () async {
    b = Bench(
      const [],
      KeptDocument(sampleReady(), place: savedOn(12, finished: true)),
    );
    expect(b.state.status, ReadingStatus.finished);
    await startAt(const PageGoTo(4));
    expect(b.state.status, ReadingStatus.playing);
    expect(b.state.position!.page, 4);
    expect(b.window.open, isFalse);
  });

  test('playing: a jump, as in the player', () async {
    b = Bench();
    await b.play();
    await startAt(const SectionGoTo('s3'));
    expect(b.state.position!.block, 'p6-b2');
    expect(b.window.open, isTrue);
  });

  test('paused: the jump, then it plays', () async {
    b = Bench();
    await b.play();
    await b.ctl.pause();
    await settle();
    await startAt(const PageGoTo(7));
    expect(b.state.status, ReadingStatus.playing);
    expect(b.state.position!.block, 'p7-b2');
    expect(b.window.open, isTrue);
  });
}
