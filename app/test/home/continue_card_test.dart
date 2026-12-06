// ST-17 D1: Home's "Continue listening" card (plan 4 row 3): its lines in
// each state, Play and Pause, and tapping it.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/home/continue_card.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');

/// The overrides that open the sample as the kept document.
List<Override> keptSample(
  Directory tmp, {
  PreviewDocument? doc,
  SavedPlace? place,
  Scope scope = const WholeScope(),
  ImportState? import,
}) {
  final d = doc ?? sampleDoc();
  return [
    importControllerProvider.overrideWith(
      () => FixedController(import ?? sampleReady(), []),
    ),
    importStoreProvider.overrideWithValue(ImportStore(tmp)),
    previewDocumentProvider.overrideWith((ref) => d),
    if (import == null || import is ImportReady)
      keptDocumentProvider.overrideWithValue(
        KeptDocument(sampleReady(), scope: scope, place: place),
      ),
    cardPauseProvider.overrideWithValue(Duration.zero),
    speedStoreProvider.overrideWithValue(MemorySpeedStore()),
    speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
    playerViewStoreProvider.overrideWithValue(
      MemoryPlayerViewStore(PlayerView.text),
    ),
  ];
}

/// A saved place on [page] of the sample (its second block).
SavedPlace placeOn(
  int page, {
  bool finished = false,
  bool sections = true,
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
      section: sections ? secOf(page) : null,
      updatedAt: '2026-12-06T00:00:00Z',
    ),
    scope,
    finished: finished,
  );
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('continue_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> frames(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<FakeEngine> home(
    WidgetTester tester, {
    PreviewDocument? doc,
    SavedPlace? place,
    Scope scope = const WholeScope(),
    ImportState? import,
  }) async {
    final engine = FakeEngine([aditi]);
    setPhone(tester);
    await pumpApp(
      tester,
      engine: engine,
      overrides: keptSample(
        tmp,
        doc: doc,
        place: place,
        scope: scope,
        import: import,
      ),
    );
    await files(tester);
    await tester.pumpAndSettle();
    return engine;
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

  Finder line(String text) =>
      find.descendant(of: find.byType(ContinueCard), matching: find.text(text));

  double progress(WidgetTester tester) => tester
      .widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byType(ContinueCard),
          matching: find.byType(LinearProgressIndicator),
        ),
      )
      .value!;

  group('the lines', () {
    testWidgets('no document: no card', (tester) async {
      await home(tester, import: const ImportIdle());
      expect(find.text('CONTINUE LISTENING'), findsNothing);
      expect(find.byType(ContinueCard), findsNothing);
      expect(find.text('Turn a document into audio'), findsOneWidget);
    });

    testWidgets('the heading, the title, the voice', (tester) async {
      await home(tester, place: placeOn(9));
      expect(find.text('CONTINUE LISTENING'), findsOneWidget);
      expect(line('Q3 Product Spec'), findsOneWidget);
      expect(line('Voice: Aditi · English (India) · 1x'), findsOneWidget);
      // Above the import card.
      expect(
        tester.getTopLeft(find.byType(ContinueCard)).dy,
        lessThan(tester.getTopLeft(find.text('Turn a document into audio')).dy),
      );
    });

    testWidgets('a saved place: its section and page', (tester) async {
      await home(tester, place: placeOn(9));
      expect(line('4. Roadmap · Page 9 of 12'), findsOneWidget);
      expect(progress(tester), 9 / 12);
    });

    testWidgets('no sections: the page only', (tester) async {
      await home(
        tester,
        doc: sampleDoc(sections: false),
        place: placeOn(9, sections: false),
      );
      expect(line('Page 9 of 12'), findsOneWidget);
    });

    testWidgets('DOCX: the approximate page', (tester) async {
      await home(
        tester,
        doc: sampleDoc(kind: PageKind.approximate),
        place: placeOn(9),
      );
      expect(line('4. Roadmap · Page 9 of about 12'), findsOneWidget);
    });

    testWidgets('TXT: the virtual page', (tester) async {
      await home(
        tester,
        doc: sampleDoc(kind: PageKind.virtual),
        place: placeOn(9),
      );
      expect(line('4. Roadmap · Virtual page 9 of 12'), findsOneWidget);
    });

    testWidgets('finished', (tester) async {
      await home(tester, place: placeOn(12, finished: true));
      expect(line('Finished'), findsOneWidget);
      expect(progress(tester), 1);
    });

    testWidgets('before any Play: the start of the document', (tester) async {
      await home(tester);
      expect(line('1. Overview · Page 1 of 12'), findsOneWidget);
      expect(progress(tester), 1 / 12);
    });

    testWidgets('before any Play: the start of the choice', (tester) async {
      await home(tester, scope: const SectionOnlyScope('s3'));
      expect(line('3. Pricing · Page 6 of 12'), findsOneWidget);
    });
  });

  group('the buttons', () {
    testWidgets('Play resumes and opens the player; then Pause', (
      tester,
    ) async {
      final e = await home(tester, place: placeOn(9));
      await tester.tap(find.bySemanticsLabel('Resume playback'));
      await frames(tester, 12);
      await files(tester);
      e.say(const SpeechStarted());
      await frames(tester);
      expect(find.byType(PlayerScreen), findsOneWidget);
      final s = container(tester).read(readingProvider);
      expect(s.status, ReadingStatus.playing);
      expect(s.position!.block, 'p9-b2');

      await tester.tap(find.byTooltip('Minimise player'));
      await frames(tester, 12);
      expect(find.byType(ContinueCard), findsOneWidget);
      expect(find.bySemanticsLabel('Pause playback'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Pause playback'));
      await frames(tester);
      expect(
        container(tester).read(readingProvider).status,
        ReadingStatus.paused,
      );
      expect(find.bySemanticsLabel('Resume playback'), findsOneWidget);
    });

    testWidgets('tapping the card opens the preview', (tester) async {
      await home(tester, place: placeOn(9));
      await tester.tap(line('Q3 Product Spec'));
      await tester.pumpAndSettle();
      await files(tester);
      await tester.pumpAndSettle();
      expect(find.byType(PreviewScreen), findsOneWidget);
      expect(
        container(tester).read(readingProvider).status,
        ReadingStatus.idle,
      );
    });
  });

  testWidgets('one screen-reader item, and Play on its own', (tester) async {
    final handle = tester.ensureSemantics();
    await home(tester, place: placeOn(9));
    expect(
      find.bySemanticsLabel(
        'Q3 Product Spec, 4. Roadmap · Page 9 of 12, voice Aditi. '
        'Opens the text.',
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Resume playback')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Q3 Product Spec'))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });
}
