// The player screen: in and out, the lines, the controls, Text and Wave
// (ST-14 tasks C1 to C4).
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/player/player_actions.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/player/wave_panel.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/theme/tokens.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('player_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold a file.
    }
  });

  /// The wave keeps moving while playing, so pumpAndSettle would never end.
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

  Future<FakeEngine> open(
    WidgetTester tester, {
    PreviewDocument? doc,
    PlayerView view = PlayerView.wave,
    MemoryPlayerViewStore? views,
    bool reduceMotion = false,
  }) async {
    final engine = FakeEngine([aditi]);
    setPhone(tester);
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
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
          views ?? MemoryPlayerViewStore(view),
        ),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    await tester.pumpAndSettle();
    return engine;
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

  Future<void> say(WidgetTester tester, FakeEngine e, SpeechEvent ev) async {
    e.say(ev);
    await frames(tester, 2);
  }

  /// Play in the bar: reading starts and the player opens.
  Future<void> play(WidgetTester tester, FakeEngine e) async {
    await tester.tap(find.text('Play'));
    await frames(tester, 12);
    await files(tester);
    await say(tester, e, const SpeechStarted());
    await files(tester);
    await frames(tester);
  }

  ReadingState reading(WidgetTester tester) =>
      container(tester).read(readingProvider);

  Position pos(WidgetTester tester, String block, [int offset = 0]) {
    final doc = container(tester).read(previewDocumentProvider).value!;
    return Position(
      documentId: doc.map.documentId,
      fingerprint: doc.map.fingerprint,
      block: block,
      offset: offset,
      page: pageOfBlockId(block)!,
      section: secOf(pageOfBlockId(block)!),
      updatedAt: '2026-12-05T00:00:00Z',
    );
  }

  Future<void> moveTo(
    WidgetTester tester,
    String block, [
    int offset = 0,
  ]) async {
    await tester.runAsync(
      () =>
          container(tester)
              .read(readingProvider.notifier)
              .moveTo(pos(tester, block, offset)),
    );
    await files(tester);
    await frames(tester);
  }

  group('C1 in and out', () {
    testWidgets('Play opens the player; Minimise keeps reading', (
      tester,
    ) async {
      final engine = await open(tester);
      await play(tester, engine);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(find.byType(NavigationBar).hitTestable(), findsNothing);
      expect(reading(tester).status, ReadingStatus.playing);
      final stops = engine.stops;
      await tester.tap(find.byTooltip('Minimise player'));
      await frames(tester, 12);
      expect(find.byType(PlayerScreen), findsNothing);
      expect(reading(tester).status, ReadingStatus.playing);
      expect(engine.stops, stops);
      expect(find.text('Pause'), findsOneWidget); // The bar.
    });

    testWidgets("the bar's where line opens it; Back closes it", (
      tester,
    ) async {
      final engine = await open(tester);
      await play(tester, engine);
      await tester.tap(find.byTooltip('Minimise player'));
      await frames(tester, 12);
      await tester.tap(find.text('Page 1 of 12 · 1. Overview'));
      await frames(tester, 12);
      expect(find.byType(PlayerScreen), findsOneWidget);
      final stops = engine.stops;
      // The phone's Back.
      await tester.binding.handlePopRoute();
      await frames(tester, 12);
      expect(find.byType(PlayerScreen), findsNothing);
      expect(reading(tester).status, ReadingStatus.playing);
      expect(engine.stops, stops);
    });

    testWidgets('Stop in the menu stops reading and closes the player', (
      tester,
    ) async {
      final engine = await open(tester);
      await play(tester, engine);
      await tester.tap(find.byTooltip('More options'));
      await frames(tester);
      expect(find.text('Read by Aditi · English (India)'), findsOneWidget);
      await tester.tap(find.text('Stop reading'));
      await frames(tester, 12);
      expect(find.byType(PlayerScreen), findsNothing);
      expect(reading(tester).status, ReadingStatus.idle);
      expect(find.text('Play'), findsOneWidget);
    });
  });

  group('C2 the screen', () {
    testWidgets('the lines follow the place', (tester) async {
      final engine = await open(tester);
      await play(tester, engine);
      expect(find.text('SECTION 1 OF 5'), findsOneWidget);
      expect(find.text('1. Overview'), findsOneWidget);
      expect(find.text('Q3 Product Spec · Page 1 of 12'), findsOneWidget);
      expect(find.text('Page 1'), findsOneWidget);
      expect(find.text('Section ends p. 2'), findsOneWidget);
      await moveTo(tester, 'p7-b3');
      expect(find.text('SECTION 3 OF 5'), findsOneWidget);
      expect(find.text('3. Pricing'), findsOneWidget);
      expect(find.text('Q3 Product Spec · Page 7 of 12'), findsOneWidget);
      expect(find.text('Section ends p. 8'), findsOneWidget);
    });

    testWidgets('the buttons call their actions; Play and Pause', (
      tester,
    ) async {
      final engine = await open(tester);
      await play(tester, engine);
      await moveTo(tester, 'p4-b2');
      expect(reading(tester).status, ReadingStatus.paused);
      expect(find.bySemanticsLabel('Resume reading'), findsOneWidget);
      await tester.tap(find.byTooltip('Next section'));
      await frames(tester);
      await files(tester);
      await frames(tester);
      expect(reading(tester).position!.block, 'p6-b2');
      await tester.tap(find.byTooltip('Previous section'));
      await frames(tester);
      await files(tester);
      await frames(tester);
      expect(reading(tester).position!.block, 'p3-b2');
      await tester.tap(find.bySemanticsLabel('Forward 15 seconds'));
      await frames(tester);
      await files(tester);
      await frames(tester);
      expect(reading(tester).position!.block, isNot('p3-b2'));
      await tester.tap(find.bySemanticsLabel('Back 15 seconds'));
      await frames(tester);
      await files(tester);
      await frames(tester);
      expect(reading(tester).position!.block, 'p3-b2');
      await tester.tap(find.bySemanticsLabel('Resume reading'));
      await frames(tester);
      await files(tester);
      await say(tester, engine, const SpeechStarted());
      expect(reading(tester).status, ReadingStatus.playing);
      await tester.tap(find.bySemanticsLabel('Pause reading'));
      await frames(tester);
      expect(reading(tester).status, ReadingStatus.paused);
    });

    testWidgets('section buttons off at the ends', (tester) async {
      final engine = await open(tester);
      await play(tester, engine);
      IconButton button(String tip) => tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip(tip),
          matching: find.byType(IconButton),
        ),
      );
      await files(tester);
      await frames(tester);
      expect(button('Previous section').onPressed, isNull);
      expect(button('Next section').onPressed, isNotNull);
      await moveTo(tester, 'p12-b4');
      await files(tester);
      await frames(tester);
      expect(button('Next section').onPressed, isNull);
    });

    testWidgets('a document with no sections', (tester) async {
      final engine = await open(tester, doc: sampleDoc(sections: false));
      await play(tester, engine);
      expect(find.textContaining('SECTION'), findsNothing);
      expect(find.text('Q3 Product Spec · Page 1 of 12'), findsOneWidget);
      expect(find.textContaining('Section ends'), findsNothing);
    });

    testWidgets('the speed and the notes', (tester) async {
      final engine = await open(tester);
      await play(tester, engine);
      final c = container(tester);
      expect(
        find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.text('1x'),
        ),
        findsOneWidget,
      );
      await tester.runAsync(() => c.read(readingProvider.notifier).finishNow());
      await frames(tester);
      expect(
        find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.text('Finished.'),
        ),
        findsOneWidget,
      );
    });
  });

  group('C3 Text view', () {
    /// The highlighted part of the current block.
    String highlighted(WidgetTester tester) {
      for (final p in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.byType(RichText),
        ),
      )) {
        String? found;
        p.text.visitChildren((span) {
          if (span is TextSpan &&
              span.style?.backgroundColor == PlayerColors.accent) {
            found = span.text;
          }
          return true;
        });
        if (found != null) return found!;
      }
      return '';
    }

    testWidgets('highlights exactly the sentence being read', (tester) async {
      final engine = await open(tester, view: PlayerView.text);
      await play(tester, engine);
      await moveTo(tester, 'p4-b3', 40);
      await files(tester);
      await frames(tester);
      expect(
        highlighted(tester),
        'It talks about the product plan, the people who use it and what '
        'changes in the third quarter of the year.',
      );
      await moveTo(tester, 'p4-b3', 3);
      await files(tester);
      await frames(tester);
      expect(highlighted(tester), 'Paragraph 43 of the sample text. ');
    });

    testWidgets('keeps the sentence in view as reading moves on', (
      tester,
    ) async {
      final engine = await open(tester, view: PlayerView.text);
      await play(tester, engine);
      for (final b in ['p5-b2', 'p5-b3', 'p5-b4', 'p6-b2']) {
        await moveTo(tester, b);
        await files(tester);
        await frames(tester, 10);
        final mark = find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.textContaining(
            filler(int.parse(b[1]) * 10 + int.parse(b[4])).substring(0, 12),
          ),
        );
        expect(mark.hitTestable(), findsOneWidget, reason: b);
      }
    });
  });

  group('C4 Wave view', () {
    WavePainter painter(WidgetTester tester) =>
        tester
                .widgetList<CustomPaint>(
                  find.descendant(
                    of: find.byType(WavePanel),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .firstWhere((p) => p.painter is WavePainter)
                .painter!
            as WavePainter;

    testWidgets('moves while playing, still when paused', (tester) async {
      final engine = await open(tester);
      await play(tester, engine);
      expect(find.byType(WavePanel), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);
      expect(painter(tester).moving, isTrue);
      await tester.tap(find.bySemanticsLabel('Pause reading'));
      // Let the button's ink fade.
      await frames(tester, 30);
      expect(painter(tester).moving, isFalse);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('never moves with reduced motion', (tester) async {
      final engine = await open(tester, reduceMotion: true);
      await play(tester, engine);
      expect(reading(tester).status, ReadingStatus.playing);
      expect(painter(tester).moving, isFalse);
      await frames(tester, 30);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the bars are hidden from screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      final engine = await open(tester);
      await play(tester, engine);
      final paint = find.descendant(
        of: find.byType(WavePanel),
        matching: find.byType(CustomPaint),
      );
      expect(
        find.ancestor(of: paint.first, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
      semantics.dispose();
    });

    test('the bars rise and fall, and rest at 0.6', () {
      expect(barScale(0, 0.3, moving: false), 0.6);
      final values = [
        for (var t = 0.0; t < 1; t += 0.05) barScale(3, t, moving: true),
      ];
      expect(values.reduce((a, b) => a < b ? a : b), closeTo(0.35, 0.05));
      expect(values.reduce((a, b) => a > b ? a : b), closeTo(1.0, 0.05));
    });
  });

  group('the switch', () {
    testWidgets('Wave first; Text is kept', (tester) async {
      final views = MemoryPlayerViewStore();
      final engine = await open(tester, views: views);
      await play(tester, engine);
      expect(find.byType(WavePanel), findsOneWidget);
      await tester.tap(find.text('Text'));
      await frames(tester);
      expect(find.byType(WavePanel), findsNothing);
      expect(views.saved, PlayerView.text);
      expect(container(tester).read(playerActionsProvider), isNull);
    });
  });
}
