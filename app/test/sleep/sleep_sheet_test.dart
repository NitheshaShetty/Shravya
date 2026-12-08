// ST-19 C1, C2: the Sleep button and its sheet, and their accessibility.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/router.dart';
import 'package:shravya/src/sleep/sleep_sheet.dart';
import 'package:shravya/src/sleep/sleep_timer.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sleep_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  Future<void> frames(WidgetTester tester, [int n = 12]) async {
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
  SleepState sleep(WidgetTester tester) =>
      container(tester).read(sleepTimerProvider);

  Future<FakeEngine> open(
    WidgetTester tester, {
    bool play = false,
    ThemeChoice choice = ThemeChoice.light,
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
        ...fixedImport(sampleReady(), []),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        cardPauseProvider.overrideWithValue(Duration.zero),
        speedStoreProvider.overrideWithValue(MemorySpeedStore(1.25)),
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
    if (play) {
      await tester.tap(find.text('Play'));
    } else {
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .push(Routes.player);
    }
    await frames(tester);
    await files(tester);
    if (play) engine.say(const SpeechStarted());
    await frames(tester, 2);
    await files(tester);
    return engine;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(SleepButton));
    await frames(tester);
    expect(find.byType(SleepSheet), findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, String row) async {
    await openSheet(tester);
    await tester.tap(find.text(row));
    await frames(tester);
  }

  testWidgets('set before Play: it waits, and the sheet closes', (
    tester,
  ) async {
    await open(tester);
    await choose(tester, '15 minutes');
    expect(find.byType(SleepSheet), findsNothing);
    expect(find.text('15:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('15:00'), findsOneWidget);
  });

  testWidgets('while playing it counts down, also with the player closed', (
    tester,
  ) async {
    await open(tester, play: true);
    await choose(tester, '15 minutes');
    await tester.pump(const Duration(seconds: 10));
    expect(sleep(tester).left.inSeconds, inInclusiveRange(888, 891));
    Navigator.of(tester.element(find.byType(PlayerScreen))).pop();
    await frames(tester);
    expect(find.byType(PlayerScreen), findsNothing);
    final before = sleep(tester).left;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect((before - sleep(tester).left).inSeconds, inInclusiveRange(19, 21));
    expect(
      container(tester).read(readingProvider).status,
      ReadingStatus.playing,
    );
  });

  testWidgets('End of section; its row is marked; Turn off', (tester) async {
    await open(tester);
    await openSheet(tester);
    expect(find.text('Turn off'), findsNothing);
    await tester.tap(find.text('End of section'));
    await frames(tester);
    expect(find.text('Section'), findsOneWidget);
    await openSheet(tester);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('Turn off'));
    await frames(tester);
    expect(sleep(tester).choice, isNull);
    expect(find.text('Sleep'), findsOneWidget);
  });

  testWidgets('with a time set, Turn off shows the time left', (tester) async {
    await open(tester);
    await choose(tester, '30 minutes');
    await openSheet(tester);
    expect(find.text('Turn off (30:00 left)'), findsOneWidget);
    // Closing changes nothing.
    Navigator.of(tester.element(find.byType(SleepSheet))).pop();
    await frames(tester);
    expect(sleep(tester).choice, const SleepMinutes(30));
  });

  testWidgets('no sections: no End of section', (tester) async {
    await tester.pumpWidget(pumpable(const SleepSheet(hasSections: false)));
    expect(find.text('End of section'), findsNothing);
    expect(find.text('60 minutes'), findsOneWidget);
  });

  testWidgets('Custom: off until valid, the message, then set', (tester) async {
    await open(tester);
    await choose(tester, 'Custom');
    FilledButton button() => tester.widget(
      find.descendant(
        of: find.byType(SleepSheet),
        matching: find.byType(FilledButton),
      ),
    );
    expect(button().onPressed, isNull);
    await tester.enterText(find.byType(PageField), '181');
    await frames(tester);
    expect(button().onPressed, isNull);
    expect(find.text('Enter 1 to 180 minutes'), findsOneWidget);
    await tester.enterText(find.byType(PageField), '20');
    await frames(tester);
    await tester.tap(find.text('Set 20 minutes'));
    await frames(tester);
    expect(sleep(tester).choice, const SleepMinutes(20));
    await openSheet(tester);
    expect(find.text('Custom: 20 minutes'), findsOneWidget);
  });

  testWidgets('Custom: the keyboard Done sets it', (tester) async {
    await open(tester);
    await choose(tester, 'Custom');
    await tester.enterText(find.byType(PageField), '1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await frames(tester);
    expect(sleep(tester).choice, const SleepMinutes(1));
    expect(find.byType(SleepSheet), findsNothing);
  });

  testWidgets('the three buttons share a row at 390 wide', (tester) async {
    await open(tester);
    double y(Finder f) => tester.getCenter(f).dy;
    final sleepY = y(find.byType(SleepButton));
    expect(y(find.widgetWithText(FilledButton, 'Go to')), closeTo(sleepY, 1));
    expect(y(find.text('1.25x').last), closeTo(sleepY, 4));
  });

  testWidgets('screen reader: the button and the rows', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Sleep timer, off')),
      isSemantics(isButton: true, hasTapAction: true, isLiveRegion: false),
    );
    await choose(tester, '15 minutes');
    expect(find.bySemanticsLabel('Sleep timer, 15 minutes left'), findsOne);
    await openSheet(tester);
    expect(
      tester.getSemantics(find.text('Sleep timer')),
      isSemantics(isHeader: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('15 minutes')),
      isSemantics(isSelected: true, isButton: true),
    );
    await tester.tap(find.text('End of section'));
    await frames(tester);
    expect(find.bySemanticsLabel('Sleep timer, end of section'), findsOne);
    semantics.dispose();
  });

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('guidelines, app ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      Future<void> check(String state, {bool contrast = true}) async {
        await frames(tester, 30);
        for (final g in [
          androidTapTargetGuideline,
          iOSTapTargetGuideline,
          labeledTapTargetGuideline,
          if (contrast) textContrastGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(g), reason: state);
        }
      }

      await open(tester, choice: choice);
      await choose(tester, '15 minutes');
      await check('the player');
      await openSheet(tester);
      await check('the sheet');
      await tester.tap(find.text('Custom'));
      await frames(tester);
      await tester.enterText(find.byType(PageField), '20');
      FocusManager.instance.primaryFocus?.unfocus();
      await check('Custom');
      // Flutter's check misreads the field's message (ST-16 D1, where its
      // colours are checked as a pair).
      await tester.enterText(find.byType(PageField), '999');
      FocusManager.instance.primaryFocus?.unfocus();
      await check('Custom, the message', contrast: false);
      semantics.dispose();
    });

    testWidgets('200% on 360 x 640, app ${choice.name}', (tester) async {
      await open(
        tester,
        choice: choice,
        size: const Size(360, 640),
        textScale: 2,
      );
      Future<void> show() async {
        await tester.scrollUntilVisible(
          find.byType(SleepButton),
          100,
          scrollable: find
              .descendant(
                of: find.byType(PlayerScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await openSheet(tester);
      }

      final inSheet = find.descendant(
        of: find.byType(SleepSheet),
        matching: find.byType(Scrollable),
      );
      await show();
      await tester.tap(find.text('15 minutes'));
      await frames(tester);
      await show();
      await tester.scrollUntilVisible(
        find.text('Custom'),
        100,
        scrollable: inSheet.first,
      );
      await tester.tap(find.text('Custom'));
      await frames(tester);
      await tester.enterText(find.byType(PageField), '999');
      await frames(tester);
      await tester.scrollUntilVisible(
        find.text('Set timer'),
        100,
        scrollable: inSheet.first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

/// The sheet alone.
Widget pumpable(Widget child) => ProviderScope(
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  ),
);
