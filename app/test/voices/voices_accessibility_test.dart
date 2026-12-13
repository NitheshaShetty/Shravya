// Touch targets, labels, contrast and large text on the Voices tab, the
// preview's voice row and "Change", in both themes (ST-12 task E1).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_engine.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import 'fake_engine.dart';

final enCode = voice('en-in-x-ena-local', 'en-IN', quality: 'very high');
final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');
final net = voice(
  'en-in-x-enc-network',
  'en-IN',
  quality: 'normal',
  needsInternet: true,
);
final lekha = voice('Lekha', 'hi-IN', name: 'Lekha', quality: 'enhanced');
final all = [enCode, aditi, net, lekha];

const gone = SavedVoice(id: 'Priya', locale: 'en-IN', name: 'Priya');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('voices_a11y_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  Future<void> guidelines(WidgetTester tester) async {
    // Colours fade when a chip or button changes state: let them end.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await withUncutPreviewText(tester, () async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }

  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<FakeEngine> openTab(
    WidgetTester tester,
    ThemeChoice choice, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final engine = FakeEngine(all, autoStart: false);
    setPhone(tester, size: size, textScale: textScale);
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      engine: engine,
      voiceStore: MemoryDefaultVoiceStore(gone),
    );
    await tapTab(tester, 'Voices');
    return engine;
  }

  Future<void> openPreview(
    WidgetTester tester,
    ThemeChoice choice, {
    String language = 'en',
    Size size = const Size(390, 1400),
    double textScale = 1,
  }) async {
    setPhone(tester, size: size, textScale: textScale);
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      engine: FakeEngine(all),
      voiceStore: MemoryDefaultVoiceStore(gone),
      overrides: [
        ...fixedImport(sampleReady(), []),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith(
          (ref) => sampleDoc(language: language),
        ),
        cardPauseProvider.overrideWithValue(Duration.zero),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('E1 Voices tab with notes and a playing row: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final engine = await openTab(tester, choice);
      expect(find.textContaining('Priya is no longer'), findsOneWidget);
      // A failed sample, then one that needs the internet, then a playing
      // one: only one row shows a state at a time.
      await tester.tap(find.byTooltip('Hear Aditi'));
      await tester.pump();
      engine.emit(const SampleFailed());
      await tester.pumpAndSettle();
      expect(find.text("Couldn't play the sample."), findsOneWidget);
      await guidelines(tester);
      await tester.tap(find.byTooltip('Hear English (India) voice 2'));
      await tester.pump();
      engine.emit(const SampleFailed(network: true));
      await tester.pumpAndSettle();
      expect(
        find.text("Needs internet. Try again when you're online."),
        findsOneWidget,
      );
      await guidelines(tester);
      await tester.tap(find.byTooltip('Hear English (India) voice 1'));
      await tester.pump();
      engine.emit(const SampleStarted());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Stop English (India) voice 1'), findsOneWidget);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 a chosen default and its message: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openTab(tester, choice);
      await tester.tap(find.text('Aditi'));
      await tester.pumpAndSettle();
      expect(find.text('Aditi is now your default voice'), findsOneWidget);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 preview voice row with both notes: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openPreview(tester, choice, language: 'ta');
      expect(find.text('No Tamil voice on this phone.'), findsOneWidget);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets(
      'E1 preview row with a missing voice, and Change: ${choice.name}',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await openPreview(tester, choice);
        expect(find.textContaining('Priya is no longer'), findsOneWidget);
        await guidelines(tester);
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        await guidelines(tester);
        semantics.dispose();
      },
    );

    testWidgets('ST-26 Get more voices, tab and Change: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openTab(tester, choice);
      await tester.scrollUntilVisible(
        find.text('Get more voices'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await guidelines(tester);
      expect(
        tester.getSize(find.byType(OutlinedButton).last).height,
        greaterThanOrEqualTo(48),
      );
      semantics.dispose();
    });

    testWidgets('ST-26 Get more voices at 200% on 360 x 640: ${choice.name}', (
      tester,
    ) async {
      await openTab(tester, choice, size: const Size(360, 640), textScale: 2);
      await tester.scrollUntilVisible(
        find.text('Get more voices'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text("Don't see your language?"), findsOneWidget);
    });

    testWidgets('ST-26 Change ends with Get more voices: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openPreview(tester, choice);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Get more voices'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 text at 200% on 360 x 640: ${choice.name}', (tester) async {
      final engine = await openTab(
        tester,
        choice,
        size: const Size(360, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byTooltip('Hear Aditi'),
        200,
        scrollable: list,
      );
      await tester.tap(find.byTooltip('Hear Aditi'));
      await tester.pump();
      engine.emit(const SampleFailed(network: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text("Needs internet. Try again when you're online."),
        200,
        scrollable: list,
      );
      await tester.scrollUntilVisible(
        find.byTooltip('Hear English (India) voice 2'),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('E1 preview row at 200% on 360 x 640: ${choice.name}', (
      tester,
    ) async {
      await openPreview(
        tester,
        choice,
        language: 'ta',
        size: const Size(360, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Get a Tamil voice'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Change'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('E1 screen reader: rows, play buttons and Change', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openTab(tester, ThemeChoice.light);
    expect(
      tester.getSemantics(find.text('Aditi')),
      isSemantics(
        label: 'Aditi, English (India), High quality',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.byTooltip('Hear Aditi')),
      isSemantics(tooltip: 'Hear Aditi', isButton: true, hasTapAction: true),
    );
    await tester.tap(find.text('Aditi'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Aditi')),
      isSemantics(
        label: 'Aditi, English (India), Default, High quality',
        isSelected: true,
        isButton: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('E1 screen reader: the preview Change button', (tester) async {
    final semantics = tester.ensureSemantics();
    await openPreview(tester, ThemeChoice.light);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Change the voice for this document, now Aditi'),
      ),
      isSemantics(
        label: 'Change the voice for this document, now Aditi',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
