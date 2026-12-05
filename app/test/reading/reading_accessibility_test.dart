// Touch targets, labels, contrast and large text on the listening bar in
// every state, and the voice row with the speed (ST-13 task E1).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/reading/listening_bar.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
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
    tmp = await Directory.systemTemp.createTemp('reading_a11y_');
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
    await tester.pumpAndSettle();
  }

  Future<void> guidelines(WidgetTester tester) async {
    // Colours fade when a button changes state: let them end.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await withUncutPreviewText(tester, () async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }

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
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    return engine;
  }

  Future<void> say(WidgetTester tester, FakeEngine e, SpeechEvent ev) async {
    e.say(ev);
    await tester.pumpAndSettle();
  }

  Finder inBar(Finder f) =>
      find.descendant(of: find.byType(ListeningBar), matching: f);

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('E1 every state of the bar: ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      final engine = await open(tester, choice);
      await guidelines(tester); // Idle.
      await tester.tap(inBar(find.text('Play')));
      await tester.pumpAndSettle();
      await guidelines(tester); // Starting.
      for (var i = 0; i < 5; i++) {
        await say(tester, engine, const SpeechStarted());
        await say(tester, engine, const SpeechDone());
      }
      await say(tester, engine, const SpeechStarted());
      expect(find.text('Page 2 has no text. Skipped.'), findsOneWidget);
      await guidelines(tester); // Playing, with a note.
      await tester.tap(inBar(find.text('Pause')));
      await tester.pumpAndSettle();
      await guidelines(tester); // Paused.
      await tester.tap(inBar(find.text('Resume')));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      await say(tester, engine, const SpeechFailed(network: true));
      await guidelines(tester); // Failed.
      await tester.tap(inBar(find.text('1.25x')));
      await tester.pumpAndSettle();
      await guidelines(tester); // The speed menu.
      semantics.dispose();
    });

    testWidgets('E1 text at 200% on 360 x 640: ${choice.name}', (tester) async {
      final engine = await open(
        tester,
        choice,
        size: const Size(360, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(inBar(find.text('Play')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await say(tester, engine, const SpeechStarted());
        await say(tester, engine, const SpeechDone());
      }
      await say(tester, engine, const SpeechStarted());
      expect(tester.takeException(), isNull);
      // The bar takes at most 40% of the screen, and scrolls inside.
      expect(
        tester.getSize(find.byType(ListeningBar)).height,
        lessThanOrEqualTo(640 * 0.4 + 1),
      );
      await tester.scrollUntilVisible(
        inBar(find.text('Page 2 has no text. Skipped.')),
        50,
        scrollable: find
            .descendant(
              of: find.byType(ListeningBar),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('E1 screen reader: the bar names its buttons', (tester) async {
    final semantics = tester.ensureSemantics();
    final engine = await open(tester, ThemeChoice.light);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Speed, 1.25x')),
      isSemantics(label: 'Speed, 1.25x', isButton: true, hasTapAction: true),
    );
    await tester.tap(inBar(find.text('Play')));
    await tester.pumpAndSettle();
    await say(tester, engine, const SpeechStarted());
    for (final label in ['Pause reading', 'Stop reading']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
    }
    await tester.tap(inBar(find.text('Pause')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Resume reading'), findsOneWidget);
    semantics.dispose();
  });
}
