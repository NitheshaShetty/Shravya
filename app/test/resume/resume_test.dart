// ST-17 C1 and C2: idle with a place, Stop keeps it, a new "Start from"
// clears it, and Play resumes from it (plan 4 row 2, reading part).
import 'package:flutter_test/flutter_test.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/listening_bar.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../go_to/go_to_test.dart' show Bench, settle;
import '../preview/sample.dart';
import 'place_saver_test.dart' show SaverBench;

final map = sampleDoc().map;

Position at(String block, int offset, {int? page}) => Position(
  documentId: map.documentId,
  fingerprint: map.fingerprint,
  block: block,
  offset: offset,
  page: page ?? pageOfBlockId(block)!,
  section: secOf(page ?? pageOfBlockId(block)!),
  updatedAt: '2026-12-06T00:00:00Z',
);

/// A bench started as after a restart with [place].
Bench restarted(SavedPlace? place) => Bench([
  keptDocumentProvider.overrideWithValue(
    KeptDocument(sampleReady(), place: place),
  ),
]);

void main() {
  (String, int) where(Position? p) => (p!.block, p.offset);

  group('C1 idle with a place', () {
    test('after a restart: idle, with the place and its scope', () async {
      final b = restarted(
        SavedPlace(at('p6-b3', 33), const SectionOnlyScope('s3')),
      );
      expect(b.state.status, ReadingStatus.idle);
      expect(where(b.state.position), ('p6-b3', 33));
      expect(b.state.scope!.toJson(), const SectionOnlyScope('s3').toJson());
      b.c.dispose();
    });

    test('a finished place: finished', () async {
      final b = restarted(
        SavedPlace(at('p12-b4', 0), const WholeScope(), finished: true),
      );
      expect(b.state.status, ReadingStatus.finished);
      b.c.dispose();
    });

    test('nothing played yet: idle, no place', () async {
      final b = restarted(null);
      expect(b.state.position, isNull);
      b.c.dispose();
    });

    test('Stop keeps the place at the sentence start, and the scope', () async {
      final b = Bench();
      await b.play(const SectionOnlyScope('s2'));
      await b.say(SpeechWord(filler(32), 50, 55));
      await b.ctl.stop();
      expect(b.state.status, ReadingStatus.idle);
      expect(where(b.state.position), ('p3-b2', 33));
      expect(b.state.scope!.toJson(), const SectionOnlyScope('s2').toJson());
      expect(b.engine.stops, greaterThan(0));
      b.c.dispose();
    });

    test('Stop when finished stays finished', () async {
      final b = Bench();
      await b.play();
      await b.ctl.finishNow();
      await settle();
      await b.ctl.stop();
      expect(b.state.status, ReadingStatus.finished);
      b.c.dispose();
    });

    test('a new "Start from" choice clears it', () async {
      final b = restarted(SavedPlace(at('p6-b3', 33), const WholeScope()));
      await b.choose(const StartFromScope(PageTarget(9)));
      await settle();
      expect(b.state.status, ReadingStatus.idle);
      expect(b.state.position, isNull);
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(b.state.position!.block, 'p9-b2'); // The choice.
      b.c.dispose();
    });

    test('"Start from the beginning" clears it too', () async {
      final b = restarted(SavedPlace(at('p6-b3', 33), const WholeScope()));
      await b.c.read(previewControllerProvider.notifier).reset();
      await settle();
      expect(b.state.position, isNull);
      b.c.dispose();
    });

    test('a choice while paused leaves the paused place', () async {
      final b = Bench();
      await b.play();
      await b.ctl.pause();
      await settle();
      final paused = b.state.position;
      await b.choose(const StartFromScope(PageTarget(9)));
      await settle();
      expect(b.state.status, ReadingStatus.paused);
      expect(b.state.position, paused);
      b.c.dispose();
    });

    test('the saved file is cleared by a choice', () async {
      final s = SaverBench();
      await s.b.play();
      await s.written();
      await s.b.ctl.stop();
      await s.written();
      final before = s.store.clears; // play() made a choice too.
      await s.b.choose(const StartFromScope(PageTarget(9)));
      await s.written();
      expect(s.store.clears, before + 1);
      s.b.c.dispose();
    });
  });

  group('C2 Play from a place', () {
    test('resumes at the saved sentence, with the saved scope', () async {
      final b = restarted(
        SavedPlace(at('p6-b3', 33), const SectionOnlyScope('s3')),
      );
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(b.state.status, ReadingStatus.playing);
      expect(where(b.state.position), ('p6-b3', 33));
      expect(b.state.scope!.toJson(), const SectionOnlyScope('s3').toJson());
      expect(b.ctl.resolved!.endBlock, 'p8-b4'); // The section's end.
      expect(b.state.movedTo, isNull);
      b.c.dispose();
    });

    test('after Stop, Play goes on from where Stop was', () async {
      final b = Bench();
      await b.play();
      await b.say(SpeechWord(filler(32), 50, 55));
      await b.ctl.stop();
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(where(b.state.position), ('p3-b2', 33));
      b.c.dispose();
    });

    test('a scope that no longer fits: the whole document', () async {
      final b = restarted(
        SavedPlace(at('p6-b3', 33), const SectionOnlyScope('gone')),
      );
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(b.state.scope, isA<WholeScope>());
      expect(where(b.state.position), ('p6-b3', 33));
      b.c.dispose();
    });

    test('a place that no longer fits moves, with the note', () async {
      final b = restarted(
        SavedPlace(at('p7-b9', 12, page: 7), const WholeScope()),
      );
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(b.state.position!.block, 'p7-b2'); // The same page.
      expect(b.state.movedTo, 7);
      expect(
        noteLine(AppLocalizationsEn(), map, b.state),
        'Your place moved to page 7.',
      );
      b.c.dispose();
    });

    test('finished: Play starts the saved scope from its start', () async {
      final b = restarted(
        SavedPlace(
          at('p8-b4', 0),
          const SectionOnlyScope('s3'),
          finished: true,
        ),
      );
      await b.ctl.play();
      await settle();
      await b.speaks();
      expect(b.state.position!.block, 'p6-b2');
      expect(b.state.scope!.toJson(), const SectionOnlyScope('s3').toJson());
      b.c.dispose();
    });

    test('the place shows before Play', () async {
      final b = restarted(SavedPlace(at('p9-b3', 33), const WholeScope()));
      expect(b.state.position!.page, 9);
      expect(b.state.position!.section, 's4');
      b.c.dispose();
    });
  });
}
