// Touch targets, labels, contrast and large text on the player with the
// banner and on the Go to sheet, with the app light and dark (ST-16 D1).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/go_to/go_to_sheet.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart';
import 'package:shravya/src/theme/app_theme.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/theme/tokens.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('goto_a11y_');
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

  /// [contrast] off: Flutter's contrast check misreads the page message
  /// (4.36 on Linux, though its colours are about 10:1); its colours are
  /// checked as a pair below, as ST-14 does.
  Future<void> guidelines(
    WidgetTester tester,
    String state, {
    bool contrast = true,
  }) async {
    await frames(tester, 30); // Ink, colour changes and the sheet end first.
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    if (!contrast) return;
    await expectLater(
      tester,
      meetsGuideline(textContrastGuideline),
      reason: state,
    );
  }

  /// The player playing in the Wave view (the Text view's paragraph has two
  /// backgrounds, which Flutter's contrast check misreads: ST-14 D1).
  Future<FakeEngine> open(
    WidgetTester tester,
    ThemeChoice choice, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final engine = FakeEngine([aditi]);
    setPhone(tester, size: size, textScale: textScale);
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      engine: engine,
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        cardPauseProvider.overrideWithValue(Duration.zero),
        speedStoreProvider.overrideWithValue(MemorySpeedStore(1.25)),
        speedPauseProvider.overrideWithValue(const Duration(milliseconds: 20)),
        playerViewStoreProvider.overrideWithValue(
          MemoryPlayerViewStore(PlayerView.wave),
        ),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play'));
    await frames(tester, 12);
    await files(tester);
    engine.say(const SpeechStarted());
    await frames(tester, 2);
    await files(tester);
    return engine;
  }

  Finder playerScroll() => find
      .descendant(
        of: find.byType(PlayerScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Go to'));
    await frames(tester, 12);
  }

  /// Goes to "4. Roadmap" from the sheet: the banner shows.
  Future<void> jump(WidgetTester tester, FakeEngine e) async {
    await openSheet(tester);
    await tester.tap(find.text('4. Roadmap'));
    await frames(tester, 12);
    await files(tester);
    e.say(const SpeechStarted());
    await frames(tester, 2);
    await files(tester);
    expect(find.text('Return to where you were'), findsOneWidget);
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('D1 the player with the banner, app ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final e = await open(tester, choice);
      await guidelines(tester, 'Playing, the Go to button');
      await jump(tester, e);
      await guidelines(tester, 'The banner');
      semantics.dispose();
    });

    testWidgets('D1 the sheet, both tabs, app ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, choice);
      await openSheet(tester);
      await guidelines(tester, 'Section tab');
      await tester.tap(find.text('Page').last);
      await frames(tester);
      await guidelines(tester, 'Page tab, empty');
      await tester.enterText(find.byType(PageField), '7');
      FocusManager.instance.primaryFocus?.unfocus();
      await guidelines(tester, 'Page tab, a page');
      await tester.enterText(find.byType(PageField), '99');
      FocusManager.instance.primaryFocus?.unfocus();
      await guidelines(tester, 'Page tab, the message', contrast: false);
      semantics.dispose();
    });

    testWidgets('D1 text at 200% on 360 x 640: banner, app ${choice.name}', (
      tester,
    ) async {
      final e = await open(
        tester,
        choice,
        size: const Size(360, 640),
        textScale: 2,
      );
      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Go to'),
        100,
        scrollable: playerScroll(),
      );
      await jump(tester, e);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Return to where you were'),
        -100,
        scrollable: playerScroll(),
      );
      // The banner wraps: the button sits under the text, both on screen.
      final text = tester.getRect(find.textContaining('Jumped from page'));
      final button = tester.getRect(find.text('Return to where you were'));
      expect(button.top, greaterThan(text.top));
      expect(button.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });

    testWidgets('D1 text at 200% on 360 x 640: the sheet, app ${choice.name}', (
      tester,
    ) async {
      await open(tester, choice, size: const Size(360, 640), textScale: 2);
      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Go to'),
        100,
        scrollable: playerScroll(),
      );
      await openSheet(tester);
      expect(tester.takeException(), isNull);
      // The last section can be reached in the list.
      await tester.scrollUntilVisible(
        find.text('5. Appendix'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(GoToSheet),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.tap(find.text('Page').last);
      await frames(tester);
      await tester.enterText(find.byType(PageField), '99');
      await frames(tester);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Go to page'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(GoToSheet),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('D1 screen reader: the button, the tabs, the Now row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, ThemeChoice.light);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Go to')),
      isSemantics(label: 'Go to', isButton: true, hasTapAction: true),
    );
    await openSheet(tester);
    expect(
      tester.getSemantics(find.text('Go to').last),
      isSemantics(isHeader: true),
    );
    expect(
      tester.getSemantics(find.text('Section')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Page')),
      isSemantics(isSelected: false),
    );
    expect(
      find.bySemanticsLabel('1. Overview, page 1, now playing'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('3. Pricing, page 6')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  test("the banner's and the sheet's colours", () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (text, background, what) in [
      (PlayerColors.bannerText, PlayerColors.banner, 'the banner'),
      (PlayerColors.background, PlayerColors.amber, 'Return'),
      (PlayerColors.text, PlayerColors.accent, 'Go to'),
      (PlayerColors.amber, PlayerColors.raised, 'Now, on its row'),
      (PlayerColors.text, PlayerColors.raised, 'the chosen row'),
      (PlayerColors.textSoft, PlayerColors.raised, 'its page'),
      (PlayerColors.textSoft, PlayerColors.background, 'a page, the hint'),
      (playerTheme().colorScheme.error, PlayerColors.background, 'the message'),
    ]) {
      expect(ratio(text, background), greaterThanOrEqualTo(4.5), reason: what);
    }
    // The banner stands out from the player (WCAG 1.4.11: 3:1 is for
    // edges that carry meaning; here the text says it all).
    expect(
      ratio(PlayerColors.amber, PlayerColors.banner),
      greaterThanOrEqualTo(3),
      reason: 'the Return button on the banner',
    );
  });
}
