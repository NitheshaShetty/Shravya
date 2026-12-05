// Touch targets, labels, contrast and large text on the player, in each
// state, Text and Wave, with the app light and dark (ST-14 task D1).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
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
    tmp = await Directory.systemTemp.createTemp('player_a11y_');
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

  /// [contrast] off: Flutter's contrast check reads the colours of a text's
  /// whole box, so it misreads text under an open menu, and the Text view's
  /// paragraph with two backgrounds (the highlight and the panel). Those
  /// colours are checked one by one in 'the player's colours' below.
  Future<void> guidelines(
    WidgetTester tester, [
    String state = '',
    bool contrast = true,
  ]) async {
    // Ink and colour changes end first.
    await frames(tester, 30);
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

  Future<FakeEngine> open(
    WidgetTester tester,
    ThemeChoice choice,
    PlayerView view, {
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
        playerViewStoreProvider.overrideWithValue(MemoryPlayerViewStore(view)),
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
    return engine;
  }

  Future<void> say(WidgetTester tester, FakeEngine e, SpeechEvent ev) async {
    e.say(ev);
    await frames(tester, 2);
    await files(tester);
  }

  ReadingController reading(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)))
          .read(readingProvider.notifier);

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final view in PlayerView.values) {
      testWidgets('D1 every state: ${view.name}, app ${choice.name}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final wave = view == PlayerView.wave;
        final engine = await open(tester, choice, view);
        await guidelines(tester, 'Starting', wave);
        for (var i = 0; i < 5; i++) {
          await say(tester, engine, const SpeechStarted());
          await say(tester, engine, const SpeechDone());
        }
        await say(tester, engine, const SpeechStarted());
        expect(find.text('Page 2 has no text. Skipped.'), findsOneWidget);
        await guidelines(tester, 'Playing, with a note', wave);
        await tester.tap(find.bySemanticsLabel('Pause reading'));
        await guidelines(tester, 'Paused', wave);
        await tester.tap(find.bySemanticsLabel('Resume reading'));
        await frames(tester);
        await files(tester);
        await say(tester, engine, const SpeechStarted());
        await say(tester, engine, const SpeechFailed(network: true));
        await guidelines(tester, 'Failed', wave);
        await tester.runAsync(() => reading(tester).finishNow());
        await guidelines(tester, 'Finished', wave);
        await tester.tap(find.byTooltip('More options'));
        await guidelines(tester, 'The menu', false);
        await tester.tapAt(const Offset(10, 400));
        await frames(tester);
        await tester.tap(find.bySemanticsLabel('Speed, 1.25x'));
        await guidelines(tester, 'The speed menu', false);
        semantics.dispose();
      });
    }

    for (final view in PlayerView.values) {
      testWidgets('D1 text at 200% on 360 x 640: ${view.name}, '
          'app ${choice.name}', (tester) async {
        final engine = await open(
          tester,
          choice,
          view,
          size: const Size(360, 640),
          textScale: 2,
        );
        await say(tester, engine, const SpeechStarted());
        expect(tester.takeException(), isNull);
        // Everything can be reached by scrolling.
        await tester.scrollUntilVisible(
          find.bySemanticsLabel('Speed, 1.25x'),
          100,
          scrollable: find
              .descendant(
                of: find.byType(PlayerScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('D1 screen reader: names, states and the switch', (tester) async {
    final semantics = tester.ensureSemantics();
    final engine = await open(tester, ThemeChoice.light, PlayerView.wave);
    await say(tester, engine, const SpeechStarted());
    await frames(tester, 10);
    for (final label in [
      'Pause reading',
      'Back 15 seconds',
      'Forward 15 seconds',
      'Speed, 1.25x',
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
        reason: label,
      );
    }
    // A section button that is off says so.
    expect(
      tester.getSemantics(find.byTooltip('Previous section')),
      isSemantics(isEnabled: false),
    );
    expect(
      tester.getSemantics(find.byTooltip('Next section')),
      isSemantics(isEnabled: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Wave')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Text')),
      isSemantics(isSelected: false),
    );
    expect(find.byTooltip('Minimise player'), findsOneWidget);
    expect(find.byTooltip('More options'), findsOneWidget);
    semantics.dispose();
  });

  test("the player's colours: every text and background pair", () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (text, background, what) in [
      (PlayerColors.text, PlayerColors.background, 'text'),
      (PlayerColors.textSoft, PlayerColors.background, 'soft text'),
      (PlayerColors.amber, PlayerColors.background, 'section line'),
      (PlayerColors.text, PlayerColors.accent, 'the highlight'),
      (PlayerColors.textDim, PlayerColors.panel, 'text around it'),
      (PlayerColors.text, PlayerColors.raised, 'the menus'),
      (PlayerColors.textSoft, PlayerColors.raised, 'the switch'),
      (PlayerColors.background, PlayerColors.text, 'the chosen switch'),
    ]) {
      expect(ratio(text, background), greaterThanOrEqualTo(4.5), reason: what);
    }
  });
}
