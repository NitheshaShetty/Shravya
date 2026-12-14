// Screenshots of Home and Settings in Light and Dark (ST-08 task G4, spec
// Q7), of the import screen (ST-09 task G2), the preview (ST-10 E2), the
// "Start from" card (ST-11 E2), the Voices tab (ST-12 E2), the
// listening bar while reading (ST-13 E2), the player (ST-14 D2), and the
// player's banner and the Go to sheet (ST-16 D2), and Home with the
// "Continue listening" card (ST-17 D3), and the Library: with items,
// empty, and the "Resume from…" sheet (ST-18 E2), and "Get more voices"
// (ST-26 B4), and natural voices: the pack card, a download, Settings'
// voice packs (ST-29 C4).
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
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/natural_engine.dart';
import 'package:shravya/src/natural/pack_state.dart';
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/privacy/policy_screen.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/preview/start_point.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/sleep/sleep_sheet.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart' show PageField;
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya_extract/shravya_extract.dart';

import 'helpers.dart';
import 'privacy/sample_policy.dart';
import 'home/continue_card_test.dart' show keptSample, placeOn;
import 'natural/fakes.dart';
import 'natural/natural_screens_test.dart' show TestDownloader, TestStore;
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
  // ST-20: progress, Cancelled, Try again.
  'reading': const ImportReading(_info, page: 12, pageCount: 120),
  'cancelled': const ImportCancelled(_info),
  'try_again': ImportProblem(
    _info,
    ImportMessage.error(ExtractionErrors.internal),
  ),
};

void main() {
  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    // ST-29 C4: natural voices. The phone is in Hindi, so the list opens
    // on Hindi with the pack card; then a download under way; then
    // Settings with a pack downloaded.
    for (final shot in ['offer', 'downloading', 'settings']) {
      testWidgets('natural_${shot}_${choice.name}', (tester) async {
        final dir = Directory.systemTemp.createTempSync('golden_natural_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final store = TestStore(Directory('${dir.path}/voices'));
        if (shot == 'settings') store.have.add(rasaPack.id);
        final downloader = TestDownloader(store);
        setPhone(tester, size: const Size(390, 844));
        await pumpApp(
          tester,
          store: MemoryThemeChoiceStore(choice),
          engine: RoutingEngine(
            FakeEngine(_voices),
            NaturalEngine(
              maker: FakeMaker(),
              player: FakeClips(),
              speechDir: Directory('${dir.path}/speech'),
              installed: store.installed,
            ),
          ),
          phoneLocale: 'hi-IN',
          overrides: [
            naturalOfferProvider.overrideWithValue(naturalVoices),
            packStoreProvider.overrideWithValue(store),
            packDownloaderProvider.overrideWithValue(downloader),
          ],
        );
        await tapTab(tester, shot == 'settings' ? 'Settings' : 'Voices');
        if (shot == 'downloading') {
          await tester.tap(find.text('Get the voice pack (189 MB)'));
          await tester.pump();
          downloader.progress!(94000000, kokoroHindiPack.size);
          await tester.pumpAndSettle();
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/natural_${shot}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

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
          overrides: [...fixedImport(state, [])],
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

    // ST-25: the top of the policy screen (a fixed short policy, so the
    // golden doesn't change with the policy's words).
    testWidgets('privacy_policy_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 844));
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        overrides: [policyMarkdownProvider.overrideWith((ref) async => sample)],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .push('/settings/privacy');
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/privacy_policy_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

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

    // ST-26 task B4: the end of the Voices list, with "Get more voices".
    testWidgets('voices_more_${choice.name}', (tester) async {
      setPhone(tester, size: const Size(390, 844));
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        engine: FakeEngine(_voices),
      );
      await tapTab(tester, 'Voices');
      await tester.scrollUntilVisible(
        find.text('Get more voices'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/voices_more_${choice.name}.png'),
      );
    }, skip: !Platform.isLinux);

    // ST-26 task B4: a Tamil document with no Tamil voice: "Get a Tamil
    // voice" under the voice row.
    testWidgets('preview_get_voice_${choice.name}', (tester) async {
      final tmp = Directory.systemTemp.createTempSync('golden_voice_');
      Directory('${tmp.path}/sample').createSync();
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } on FileSystemException {
          // A write started in fake time may still hold a file.
        }
      });
      setPhone(tester, size: const Size(390, 844));
      await pumpApp(
        tester,
        store: MemoryThemeChoiceStore(choice),
        engine: FakeEngine(_voices),
        overrides: [
          ...fixedImport(sampleReady(), []),
          importStoreProvider.overrideWithValue(ImportStore(tmp)),
          previewDocumentProvider.overrideWith(
            (ref) => sampleDoc(language: 'ta'),
          ),
          cardPauseProvider.overrideWithValue(Duration.zero),
        ],
      );
      GoRouterHelper(tester.element(find.byType(NavigationBar)))
          .go('/home/preview');
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Get a Tamil voice'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/preview_get_voice_${choice.name}.png'),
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
          ...fixedImport(sampleReady(), []),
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
            ...fixedImport(sampleReady(), []),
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
          ...fixedImport(sampleReady(), []),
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

    // ST-19 task C2: the player with a timer, the sheet with it, Custom
    // with 20 typed.
    for (final shot in ['player', 'sheet', 'custom']) {
      testWidgets('sleep_${shot}_${choice.name}', (tester) async {
        await sleepShot(tester, choice, shot);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/sleep_${shot}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

    // ST-18 task E2: the Library with four items in different states, the
    // empty Library, and the "Resume from…" sheet for the open item.
    for (final shot in ['items', 'empty', 'resume_from']) {
      testWidgets('library_${shot}_${choice.name}', (tester) async {
        await libraryShot(
          tester,
          choice,
          empty: shot == 'empty',
          sheet: shot == 'resume_from',
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/library_${shot}_${choice.name}.png'),
        );
      }, skip: !Platform.isLinux);
    }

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

/// The Library tab on 6 December 2026: the sample (open, starred, on page
/// 9), a page range part read, a DOCX never played, a TXT listened to the
/// end; or no items. [sheet]: "Resume from…" for the sample.
Future<void> libraryShot(
  WidgetTester tester,
  ThemeChoice choice, {
  bool empty = false,
  bool sheet = false,
}) async {
  setPhone(tester, size: const Size(390, 844));
  final tmp = await tester.runAsync(
    () => Directory.systemTemp.createTemp('library_shot_'),
  );
  addTearDown(() async {
    try {
      await tmp!.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });
  final now = DateTime(2026, 12, 6, 9);
  LibraryItem item(
    String id,
    String title,
    DocType type,
    PageKind kind, {
    required DateTime added,
    DateTime? played,
    SavedPlace? place,
    Scope scope = const WholeScope(),
    bool favourite = false,
    int pages = 12,
  }) => LibraryItem(
    ready: ImportReady(
      ImportInfo(name: '$id.pdf', sizeBytes: 1, type: type, id: id),
      pages,
      5,
      null,
      100,
    ),
    info: ItemInfo(
      added: added,
      pages: pages,
      pageKind: kind,
      language: 'en',
      title: title,
      favourite: favourite,
      lastPlayed: played,
    ),
    place: place,
    scope: scope,
    sizeBytes: 9 << 20,
  );

  final items = empty
      ? <LibraryItem>[]
      : [
          item(
            sampleInfo.id!,
            'Q3 Product Spec',
            DocType.pdf,
            PageKind.pdf,
            added: DateTime(2026, 12, 5),
            played: DateTime(2026, 12, 6, 8),
            place: placeOn(9),
            favourite: true,
          ),
          item(
            'paper',
            'Research Paper: Speech Models',
            DocType.pdf,
            PageKind.pdf,
            added: DateTime(2026, 11, 20),
            played: DateTime(2026, 12, 4),
            place: placeOn(6, scope: const PageRangeScope(4, 8)),
            scope: const PageRangeScope(4, 8),
          ),
          item(
            'handbook',
            'Onboarding Handbook',
            DocType.docx,
            PageKind.approximate,
            added: DateTime(2026, 12, 6, 7),
            pages: 48,
          ),
          item(
            'proposal',
            'Client Proposal Draft',
            DocType.txt,
            PageKind.virtual,
            added: DateTime(2025, 10, 2),
            played: DateTime(2026, 11, 1),
            place: placeOn(12, finished: true),
            favourite: true,
          ),
        ];
  await pumpApp(
    tester,
    store: MemoryThemeChoiceStore(choice),
    engine: FakeEngine(_voices),
    overrides: [
      ...keptSample(
        tmp!,
        place: placeOn(9),
        import: empty ? const ImportIdle() : null,
      ),
      startLibraryProvider.overrideWithValue(items),
      libraryClockProvider.overrideWithValue(() => now),
      libraryFactsProvider.overrideWith(
        (ref, id) async => LibraryFacts(sections: sampleDoc().map.sections),
      ),
    ],
  );
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
  await tapTab(tester, 'Library');
  if (!sheet) return;
  await tester.tap(find.byTooltip('More options for Q3 Product Spec'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Resume from…'));
  await tester.pump();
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

/// The sleep timer set to 15 minutes while reading page 3: the [shot] is
/// the player, the sheet, or its Custom field.
Future<void> sleepShot(
  WidgetTester tester,
  ThemeChoice choice,
  String shot,
) async {
  await playerShot(tester, choice, PlayerView.wave);
  await tester.tap(find.text('Sleep'));
  await _frames(tester, 20);
  await tester.tap(find.text('15 minutes'));
  await _frames(tester, 30);
  if (shot == 'player') return;
  await tester.tap(find.byType(SleepButton));
  await _frames(tester, 20);
  if (shot == 'sheet') return;
  await tester.tap(find.text('Custom'));
  await _frames(tester);
  await tester.enterText(find.byType(PageField), '20');
  // No cursor in the picture: it blinks.
  FocusManager.instance.primaryFocus?.unfocus();
  await _frames(tester, 20);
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
      ...fixedImport(sampleReady(), []),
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
