// ST-29 C4: touch targets, labels, contrast and large text on the natural
// voices' screens: the voice list with the pack card in each state, a
// downloaded pack, and Settings' "Voice packs", in both themes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/natural/catalog.dart';
import 'package:shravya/src/natural/downloader.dart';
import 'package:shravya/src/natural/natural_engine.dart';
import 'package:shravya/src/natural/pack_state.dart';
import 'package:shravya/src/natural/routing_engine.dart';
import 'package:shravya/src/theme/theme_choice.dart';

import '../helpers.dart';
import '../voices/fake_engine.dart';
import 'fakes.dart';
import 'natural_screens_test.dart' show TestDownloader, TestStore, aditi, lekha;

void main() {
  late Directory dir;
  late TestStore store;
  late TestDownloader downloader;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('natural-a11y');
    store = TestStore(Directory('${dir.path}/voices'));
    downloader = TestDownloader(store);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> guidelines(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  Future<void> open(
    WidgetTester tester,
    ThemeChoice choice, {
    String tab = 'Voices',
    double textScale = 1,
  }) async {
    setPhone(tester, size: const Size(390, 844), textScale: textScale);
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      engine: RoutingEngine(
        FakeEngine([aditi, lekha]),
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
    await tapTab(tester, tab);
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final scale in [1.0, 2.0]) {
      final name = '${choice.name}, text ${(scale * 100).round()}%';

      testWidgets('the pack card: offer, downloading, failed ($name)', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await open(tester, choice, textScale: scale);
        // The phone is in Hindi: the list starts there, with the card.
        final get = find.text('Get the voice pack (189 MB)');
        await scrollTo(tester, get);
        await guidelines(tester);

        await tester.tap(get);
        await tester.pump();
        downloader.progress!(94000000, kokoroHindiPack.size);
        await tester.pump();
        await scrollTo(tester, find.text('Cancel'));
        expect(
          find.bySemanticsLabel('Downloading: 94 of 189 MB'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Cancel the voice pack download'),
          findsOneWidget,
        );
        await guidelines(tester);

        downloader.running!.completeError(
          const DownloadFailed(DownloadProblem.network),
        );
        await tester.pumpAndSettle();
        await scrollTo(tester, find.text('Try again'));
        await guidelines(tester);
        semantics.dispose();
      });

      testWidgets('downloaded: natural rows with samples ($name)', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        store.have.add(kokoroHindiPack.id);
        await open(tester, choice, textScale: scale);
        await scrollTo(tester, find.byTooltip('Hear Ananya'));
        expect(
          find.bySemanticsLabel(
            'Ananya, Hindi (India), Natural, Female, Voice by Kokoro',
          ),
          findsOneWidget,
        );
        await guidelines(tester);
        semantics.dispose();
      });

      testWidgets('Settings: voice packs with Remove ($name)', (tester) async {
        final semantics = tester.ensureSemantics();
        store.have.add(rasaPack.id);
        await open(tester, choice, tab: 'Settings', textScale: scale);
        await scrollTo(tester, find.text('Remove'));
        expect(
          find.bySemanticsLabel(
            'Remove the voice pack for Bengali, Kannada, Malayalam, Marathi, '
            'Punjabi, Tamil, Telugu. Frees 80 MB',
          ),
          findsOneWidget,
        );
        await guidelines(tester);
        semantics.dispose();
      });
    }
  }
}
