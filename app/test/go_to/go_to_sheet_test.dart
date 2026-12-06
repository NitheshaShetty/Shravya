// ST-16 C1 and C2: the Go to button, the sheet (plan 4 row 1) and the
// banner (row 3, screen part).
import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/go_to/go_to_sheet.dart';
import 'package:shravya/src/go_to/jumped_banner.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/router.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/maps.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

const span = Duration(milliseconds: 300);

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('goto_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  Future<void> frames(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

  ReadingState reading(WidgetTester tester) =>
      container(tester).read(readingProvider);

  /// The player, opened before anything was played (Text view: no wave
  /// moving, so frames settle).
  /// [window]: the Return window; long, so a slow machine cannot use it up
  /// (its listening time is measured in real time).
  Future<FakeEngine> open(
    WidgetTester tester, {
    PreviewDocument? doc,
    Duration window = const Duration(seconds: 30),
  }) async {
    final engine = FakeEngine([aditi]);
    setPhone(tester);
    await pumpApp(
      tester,
      engine: engine,
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => doc ?? sampleDoc()),
        cardPauseProvider.overrideWithValue(Duration.zero),
        speedStoreProvider.overrideWithValue(MemorySpeedStore()),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        playerViewStoreProvider.overrideWithValue(
          MemoryPlayerViewStore(PlayerView.text),
        ),
        returnWindowProvider.overrideWithValue(window),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    await tester.pumpAndSettle();
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .push(Routes.player);
    await frames(tester, 12);
    await files(tester);
    await frames(tester);
    return engine;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Go to'));
    await frames(tester, 12);
  }

  Future<void> pageTab(WidgetTester tester) async {
    await tester.tap(find.text('Page').last);
    await frames(tester);
  }

  Future<void> typePage(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(PageField), text);
    await frames(tester);
  }

  /// Lets a jump that was started from the sheet finish.
  Future<void> jumped(WidgetTester tester) async {
    await files(tester);
    await frames(tester);
  }

  testWidgets('the button is in the player before anything was played', (
    tester,
  ) async {
    await open(tester);
    expect(find.widgetWithText(FilledButton, 'Go to'), findsOneWidget);
    expect(find.byIcon(Icons.list), findsOneWidget);
  });

  testWidgets('it opens the sheet: title, both tabs, Section first', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    expect(find.byType(GoToSheet), findsOneWidget);
    final sheet = find.byType(GoToSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Go to')),
      findsOneWidget,
    );
    expect(find.text('Section'), findsOneWidget);
    expect(find.text('Page'), findsOneWidget);
    expect(find.byType(SectionRow), findsNWidgets(5));
    expect(find.byType(PageField), findsNothing);
  });

  testWidgets('tapping a section closes the sheet and goes there, paused', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await tester.tap(find.text('3. Pricing'));
    await frames(tester, 12);
    await jumped(tester);
    expect(find.byType(GoToSheet), findsNothing);
    expect(reading(tester).status, ReadingStatus.paused);
    expect(reading(tester).position!.block, 'p6-b2');
    // Before anything was played: no Return (spec 5).
    expect(container(tester).read(goToProvider).open, isFalse);
  });

  testWidgets('the section being read is marked Now', (tester) async {
    await open(tester);
    await tester.runAsync(
      () => container(tester).read(goToProvider.notifier).go(const PageGoTo(9)),
    );
    await jumped(tester);
    await openSheet(tester);
    final row = tester.widget<SectionRow>(
      find.widgetWithText(SectionRow, '4. Roadmap'),
    );
    expect(row.now, isTrue);
    expect(find.text('Now'), findsOneWidget);
    expect(
      find.bySemanticsLabel('4. Roadmap, page 9, now playing'),
      findsOneWidget,
    );
  });

  testWidgets('a long list opens with the section being read in view', (
    tester,
  ) async {
    await open(tester, doc: longDoc());
    await tester.runAsync(
      () =>
          container(tester)
              .read(goToProvider.notifier)
              .go(const SectionGoTo('m40')),
    );
    await jumped(tester);
    await openSheet(tester);
    expect(find.text('Part 40').hitTestable(), findsOneWidget);
    expect(find.text('Part 3'), findsNothing);
  });

  testWidgets('Page tab: range, hint, button; Go to page goes there', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await pageTab(tester);
    expect(find.text('Go to page'), findsWidgets);
    expect(find.text('Page 1 to 12'), findsOneWidget);
    // Empty: the button is disabled.
    final button = find.widgetWithText(FilledButton, 'Go to page');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await typePage(tester, '7');
    expect(find.text('In 3. Pricing · PDF page 7'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Go to page 7'));
    await frames(tester, 12);
    await jumped(tester);
    expect(find.byType(GoToSheet), findsNothing);
    expect(reading(tester).position!.page, 7);
  });

  testWidgets('Page tab: a bad page gives the message, button off', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await pageTab(tester);
    for (final bad in ['0', '13', '2.5', 'x']) {
      await typePage(tester, bad);
      expect(
        find.text('Enter a page from 1 to 12'),
        findsOneWidget,
        reason: bad,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Go to page'),
            )
            .onPressed,
        isNull,
        reason: bad,
      );
    }
  });

  testWidgets("the keyboard's Done goes too", (tester) async {
    await open(tester);
    await openSheet(tester);
    await pageTab(tester);
    await typePage(tester, '4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await frames(tester, 12);
    await jumped(tester);
    expect(find.byType(GoToSheet), findsNothing);
    expect(reading(tester).position!.page, 4);
  });

  testWidgets('a page with no text: the next page, with the note', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await pageTab(tester);
    await typePage(tester, '2');
    await tester.tap(find.widgetWithText(FilledButton, 'Go to page 2'));
    await frames(tester, 12);
    await jumped(tester);
    expect(reading(tester).position!.block, 'p3-b2');
    expect(find.text('Page 2 has no text. Skipped.'), findsOneWidget);
  });

  testWidgets('no sections: the Page tab only, with the line', (tester) async {
    await open(tester, doc: sampleDoc(sections: false));
    await openSheet(tester);
    expect(
      find.text(
        'No sections were found in this document. Choose a page instead.',
      ),
      findsOneWidget,
    );
    expect(find.byType(SegmentedButton<GoToTab>), findsNothing);
    expect(find.byType(PageField), findsOneWidget);
  });

  testWidgets('closing without choosing changes nothing', (tester) async {
    await open(tester);
    await tester.runAsync(
      () => container(tester).read(goToProvider.notifier).go(const PageGoTo(5)),
    );
    await jumped(tester);
    final before = reading(tester).position;
    await openSheet(tester);
    await pageTab(tester);
    await typePage(tester, '9');
    await tester.binding.handlePopRoute(); // The phone's Back.
    await frames(tester, 12);
    expect(find.byType(GoToSheet), findsNothing);
    expect(reading(tester).position, before);
    expect(find.byType(GoToSheet), findsNothing);
  });

  group('C2 the banner', () {
    /// Plays from page 3; the engine starts speaking.
    Future<void> play(WidgetTester tester, FakeEngine e) async {
      // Started as a tap would, in the test's time.
      unawaited(container(tester).read(readingProvider.notifier).play());
      await frames(tester, 12);
      await files(tester);
      e.say(const SpeechStarted());
      await files(tester);
      await frames(tester);
    }

    Future<void> goToSection(WidgetTester tester, String title) async {
      await openSheet(tester);
      await tester.tap(find.text(title));
      await frames(tester, 12);
      await jumped(tester);
    }

    testWidgets('after a jump: "Jumped from page 1" and Return', (
      tester,
    ) async {
      final e = await open(tester);
      await play(tester, e);
      expect(find.byType(JumpedBanner), findsOneWidget);
      expect(find.text('Return to where you were'), findsNothing);
      final from = reading(tester).position!.page;
      await goToSection(tester, '4. Roadmap');
      e.say(const SpeechStarted());
      await jumped(tester);
      expect(find.text('Jumped from page $from'), findsOneWidget);
      expect(find.text('Return to where you were'), findsOneWidget);
    });

    testWidgets('one live item for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final e = await open(tester);
      await play(tester, e);
      final from = reading(tester).position!.page;
      await goToSection(tester, '4. Roadmap');
      final node = tester.getSemantics(find.text('Return to where you were'));
      final data = node.getSemanticsData();
      expect(data.label, contains('Jumped from page $from'));
      expect(data.label, contains('Return to where you were'));
      expect(data.flagsCollection.isLiveRegion, isTrue);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('Return goes back; the banner goes', (tester) async {
      final e = await open(tester);
      await play(tester, e);
      final first = container(tester)
          .read(readingProvider.notifier)
          .sentencePosition!;
      await goToSection(tester, '4. Roadmap');
      e.say(const SpeechStarted());
      await jumped(tester);
      await tester.tap(find.text('Return to where you were'));
      await jumped(tester);
      e.say(const SpeechStarted());
      await jumped(tester);
      expect(find.text('Return to where you were'), findsNothing);
      expect(reading(tester).position!.block, first.block);
      expect(reading(tester).status, ReadingStatus.playing);
    });

    testWidgets('the banner goes after its time of listening', (tester) async {
      final e = await open(tester, window: span);
      await play(tester, e);
      await goToSection(tester, '4. Roadmap');
      e.say(const SpeechStarted());
      await jumped(tester);
      expect(find.text('Return to where you were'), findsOneWidget);
      // The listening time is measured in real time; its timer in the
      // test's time.
      await tester.runAsync(() => Future<void>.delayed(span * 1.5));
      await tester.pump(span * 2);
      await frames(tester);
      expect(find.text('Return to where you were'), findsNothing);
    });

    testWidgets('no banner before anything was played', (tester) async {
      await open(tester);
      await goToSection(tester, '4. Roadmap');
      expect(find.text('Return to where you were'), findsNothing);
    });
  });
}

/// 58 sections in reading order, one per page from page 3 to 60.
PreviewDocument longDoc() {
  final base = sampleDoc(pages: 60, sections: false);
  final m = base.map;
  final sections = [
    for (var i = 3; i <= 60; i++)
      Section(
        id: 'm$i',
        title: 'Part $i',
        level: 1,
        parent: null,
        startBlock: 'p$i-b2',
        startPage: i,
      ),
  ];
  return PreviewDocument(
    map(
      pages: m.totals.pages,
      sections: sections.length,
      sectionList: sections,
      pageInfos: m.pages,
    ),
    base.cache,
  );
}
