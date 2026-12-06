// Screenshots of Home and Settings in Light and Dark (ST-08 task G4, spec
// Q7), of the import screen (ST-09 task G2), the preview (ST-10 E2), the
// "Start from" card (ST-11 E2), the Voices tab (ST-12 E2), the
// listening bar while reading (ST-13 E2), the player (ST-14 D2), and the
// player's banner and the Go to sheet (ST-16 D2), and Home with the
// "Continue listening" card (ST-17 D3).
// Linux only: font drawing differs a little between systems. CI makes and
// checks them; locally they are skipped.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_message.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/preview/start_point.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart' show PageField;
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'helpers.dart';
import 'home/continue_card_test.dart' show keptSample, placeOn;
import 'import/fakes.dart';
import 'preview/sample.dart';
import 'voices/fake_engine.dart';

/// The Voices tab's voices: names, codes, tags, two languages.
final _voices = [
  voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high'),
  voice('en-in-x-ena-local', 'en-IN', quality: 'very high'),
  voice('en-in-x-enc-network', 'en-IN', quality: 'normal', needsInternet: true),
  voice('en-in-x-end-local', 'en-IN', quality: 'normal'),
  voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced'),
  voice('en-us-x-sfg-local', 'en-US', quality: 'high'),
];

const _info = ImportInfo(
  name: 'Annual report 2024.pdf',
  sizeBytes: 2516582,
  type: DocType.pdf,
  id: 'id',
);

final _import = <String, ImportState>{
  'checked': const ImportChecked(_info),
  'problem': ImportProblem(
    _info,
    ImportMessage.error(ExtractionErrors.encrypted),
  ),
};

void main() {
  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final tab in ['Home', 'Settings']) {
      testWidgets('${tab.toLowerCase()}_${choice.name}', (tester) async {
        setPhone(tester, size: const Size(390, 844));
        await pumpApp(tester, store: MemoryThemeChoiceStore(choice));
        await tapTab(tester, tab);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${tab.toLowerCase()}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    for (final MapEntry(key: name, value: state) in _import.entries) {
      testWidgets('import_${name}_${choice.name}', (tester) async {
        setPhone(tester, size: const Size(390, 844));
        await pumpApp(
          tester,
          store: MemoryThemeChoiceStore(choice),
          overrides: [
            importControllerProvider.overrideWith(
              () => FixedController(state, []),
            ),
          ],
        );
        GoRouterHelper(tester.element(find.byType(NavigationBar)))
            .go('/home/import');
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/import_${name}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    // ST-12 task E2: the Voices tab, with a default voice chosen.
    testWidgets('voices_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 844));
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        engine: FakeEngine(_voices),
        voiceStore: MemoryDefaultVoiceStore(
          const SavedVoice(id: 'Aditi', locale: 'en-IN', name: 'Aditi'),
        ),
      );
      await tapTab(tester, 'Voices');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/voices_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    // ST-10 task E2: the top of a PDF with a start point and skipped text,
    // then the sheet. Since ST-11 the "Start from" card and the scope line
    // are in the header: the screen is taller to show the text under them.
    testWidgets('preview_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 1400));
      final doc = sampleDoc();
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        overrides: [
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          previewDocumentProvider.overrideWith((ref) => doc),
          cardPauseProvider.overrideWithValue(Duration.zero),
        ],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .go('/home/preview');
      await tester.pumpAndSettle();
      ProviderScope.containerOf(tester.element(find.byType(PreviewScreen)))
          .read(previewControllerProvider.notifier)
          .state = PreviewSettings(
        scope: scopeAt(block(1, 3, 'x')),
        resolved: resolvedAt(
          doc.map,
          block(1, 3, 'x'),
          now: DateTime.utc(2026),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/preview_${choice.name}.png'),
      );
      await tester.tap(
        find.text('This spec covers the plan for the third quarter.'),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/preview_sheet_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    // ST-11 task E2: the card on the Section tab (a section chosen,
    // "only this section" on) and on the Page tab with a range.
    for (final tab in ['section', 'page']) {
      testWidgets('start_from_${tab}_${choice.name}', (tester) async {
        setPhone(tester, size: const Size(390, 1400));
        await pumpApp(
          tester,
          store: MemoryThemeChoiceStore(choice),
          overrides: [
            importControllerProvider.overrideWith(
              () => FixedController(sampleReady(), []),
            ),
            previewDocumentProvider.overrideWith((ref) => sampleDoc()),
            cardPauseProvider.overrideWithValue(Duration.zero),
          ],
        );
        GoRouterHelper(tester.element(find.byType(NavigationBar)))
            .go('/home/preview');
        await tester.pumpAndSettle();
        if (tab == 'section') {
          await tester.tap(find.text('3. Pricing'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Play only this section, then stop'));
        } else {
          await tester.tap(find.text('Page'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.ancestor(
              of: find.text('Start at page'),
              matching: find.byType(TextField),
            ),
            '4',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Stop at page'));
        }
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/start_from_${tab}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }
    // ST-13 task E2: reading page 3, after page 2 was skipped, at 1.25x;
    // the text has followed the reading.
    testWidgets('reading_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 844));
      final engine = FakeEngine(_voices);
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        engine: engine,
        overrides: [
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          previewDocumentProvider.overrideWith((ref) => sampleDoc()),
          cardPauseProvider.overrideWithValue(Duration.zero),
          speedStoreProvider.overrideWithValue(MemorySpeedStore(1.25)),
        ],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .go('/home/preview');
      await tester.pumpAndSettle();
      // Play opens the player (ST-14): close it to see the bar.
      await playFromBar(tester, find.text('Play'));
      for (var i = 0; i < 5; i++) {
        engine.say(const SpeechStarted());
        await tester.pumpAndSettle();
        engine.say(const SpeechDone());
        await tester.pumpAndSettle();
      }
      engine.say(const SpeechStarted());
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/reading_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    // ST-14 task D2: the player while reading page 3 of 2. Market, after
    // page 2 was skipped, at 1.25x; Wave and Text. Dark in both themes.
    for (final view in PlayerView.values) {
      testWidgets('player_${view.name}_${choice.name}', (tester) async {
        await playerShot(tester, choice, view);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/player_${view.name}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    // ST-17 task D3: Home with the kept document, its place on page 9.
    testWidgets('home_continue_${choice.name}', (tester) async {
      await continueShot(tester, choice);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/home_continue_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    // ST-16 task D2: after a Go to from page 3 to "4. Roadmap", the banner;
    // the Go to sheet's two tabs (the page tab with page 7 typed).
    testWidgets('player_banner_${choice.name}', (tester) async {
      await bannerShot(tester, choice);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/player_banner_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    for (final tab in ['section', 'page']) {
      testWidgets('go_to_${tab}_${choice.name}', (tester) async {
        await goToSheetShot(tester, choice, page: tab == 'page');
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/go_to_${tab}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }
  }
}

/// Home with the sample kept, its place on page 9 ("4. Roadmap").
Future<void> continueShot(WidgetTester tester, ThemeChoice choice) async {
  setPhone(tester, size: const Size(390, 844));
  final tmp = await tester.runAsync(
    () => Directory.systemTemp.createTemp('continue_shot_'),
  );
  addTearDown(() async {
    try {
      await tmp!.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });
  await pumpApp(
    tester,
    store: MemoryThemeChoiceStore(choice),
    engine: FakeEngine(_voices),
    overrides: keptSample(tmp!, place: placeOn(9)),
  );
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The Go to sheet over the player reading page 3: the Section tab, or the
/// Page tab with page 7 typed.
Future<FakeEngine> goToSheetShot(
  WidgetTester tester,
  ThemeChoice choice, {
  required bool page,
}) async {
  final engine = await playerShot(tester, choice, PlayerView.wave);
  await tester.tap(find.widgetWithText(FilledButton, 'Go to'));
  await _frames(tester, 20);
  if (!page) return engine;
  await tester.tap(find.text('Page').last);
  await _frames(tester);
  await tester.enterText(find.byType(PageField), '7');
  // No cursor in the picture: it blinks.
  FocusManager.instance.primaryFocus?.unfocus();
  await _frames(tester, 20);
  return engine;
}

/// The player after a Go to from page 3 to "4. Roadmap": the banner.
Future<void> bannerShot(WidgetTester tester, ThemeChoice choice) async {
  final engine = await goToSheetShot(tester, choice, page: false);
  await tester.tap(find.text('4. Roadmap'));
  await _frames(tester, 20);
  engine.say(const SpeechStarted());
  await _frames(tester, 20);
}

/// The player while reading page 3, in [view]. Gives the fake engine.
Future<FakeEngine> playerShot(
  WidgetTester tester,
  ThemeChoice choice,
  PlayerView view,
) async {
  setPhone(tester, size: const Size(390, 844));
  final engine = FakeEngine(_voices);
  await pumpApp(
    tester,
    store: MemoryThemeChoiceStore(choice),
    engine: engine,
    overrides: [
      importControllerProvider.overrideWith(
        () => FixedController(sampleReady(), []),
      ),
      previewDocumentProvider.overrideWith((ref) => sampleDoc()),
      cardPauseProvider.overrideWithValue(Duration.zero),
      speedStoreProvider.overrideWithValue(MemorySpeedStore(1.25)),
      playerViewStoreProvider.overrideWithValue(MemoryPlayerViewStore(view)),
    ],
  );
  GoRouterHelper(tester.element(find.byType(NavigationBar)))
      .go('/home/preview');
  await tester.pumpAndSettle();
  await tester.tap(find.text('Play'));
  // The wave moves while reading: pump set times, never to settle.
  Future<void> frames([int n = 12]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  await frames();
  for (var i = 0; i < 5; i++) {
    engine.say(const SpeechStarted());
    await frames(2);
    engine.say(const SpeechDone());
    await frames(2);
  }
  engine.say(const SpeechStarted());
  await frames(20);
  return engine;
}
