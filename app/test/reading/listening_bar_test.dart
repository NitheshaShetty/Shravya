// The listening bar, following the text, and leaving (ST-13 tasks D1, D2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');
final net = voice('en-in-x-enc-network', 'en-IN', needsInternet: true);

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('listening_bar_');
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

  Future<FakeEngine> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double speed = 1.0,
    MemorySpeedStore? speeds,
  }) async {
    final engine = FakeEngine([aditi]);
    setPhone(tester, size: size);
    await pumpApp(
      tester,
      engine: engine,
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        cardPauseProvider.overrideWithValue(Duration.zero),
        speedStoreProvider.overrideWithValue(speeds ?? MemorySpeedStore(speed)),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await tester.pumpAndSettle();
    await files(tester);
    return engine;
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(NavigationBar)));

  Future<void> say(WidgetTester tester, FakeEngine e, SpeechEvent ev) async {
    e.say(ev);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, Scope scope) async {
    final c = container(tester);
    final doc = await c.read(previewDocumentProvider.future);
    final resolved = await resolveScope(
      doc!.map,
      PreviewChunkSource(doc),
      scope,
    );
    await tester.runAsync(
      () => c.read(previewControllerProvider.notifier).choose(scope, resolved),
    );
    await tester.pumpAndSettle();
  }

  group('D1 the bar', () {
    testWidgets('idle: Play and the speed', (tester) async {
      await open(tester);
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('1x'), findsOneWidget);
      expect(find.text('Stop'), findsNothing);
      expect(find.text('Aditi · English (India) · 1x'), findsOneWidget);
    });

    testWidgets('the scope label, as ST-11 says it', (tester) async {
      await open(tester);
      await choose(tester, const PageRangeScope(4, 5));
      expect(find.text('Play pages 4 to 5'), findsOneWidget);
      await choose(tester, const SectionOnlyScope('s3'));
      expect(find.text('Play 3. Pricing only'), findsOneWidget);
      await choose(tester, const StartFromScope(PageTarget(6)));
      expect(find.text('Play'), findsOneWidget);
    });

    testWidgets('play, pause, resume, stop', (tester) async {
      final engine = await open(tester);
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      expect(engine.queued, hasLength(3));
      expect(find.text('Starting…'), findsOneWidget);
      await say(tester, engine, const SpeechStarted());
      expect(find.text('Page 1 of 12 · 1. Overview'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Page 1 of 12 · 1. Overview'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(engine.prepared, hasLength(2));
      await say(tester, engine, const SpeechStarted());
      expect(find.text('Pause'), findsOneWidget);
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Stop'), findsNothing);
    });

    testWidgets('the speed menu changes and keeps the speed', (tester) async {
      final speeds = MemorySpeedStore();
      await open(tester, speeds: speeds);
      await tester.tap(find.text('1x').last);
      await tester.pumpAndSettle();
      for (final s in ['0.5x', '0.75x', '1.25x', '1.5x', '1.75x', '2x']) {
        expect(find.text(s), findsOneWidget);
      }
      await tester.tap(find.text('1.5x'));
      await tester.pumpAndSettle();
      expect(speeds.saved, 1.5);
      expect(find.text('Aditi · English (India) · 1.5x'), findsOneWidget);
    });

    testWidgets('pages with no text, finished, and failures', (tester) async {
      final engine = await open(tester);
      await choose(tester, const PageRangeScope(1, 3));
      await tester.tap(find.text('Play pages 1 to 3'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await say(tester, engine, const SpeechStarted());
        await say(tester, engine, const SpeechDone());
      }
      await say(tester, engine, const SpeechStarted());
      expect(find.text('Page 2 has no text. Skipped.'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await say(tester, engine, const SpeechDone());
        if (i < 2) await say(tester, engine, const SpeechStarted());
      }
      expect(find.text('Finished pages 1 to 3.'), findsOneWidget);
      expect(find.text('Play again'), findsOneWidget);
      await tester.tap(find.text('Play again'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      await say(tester, engine, const SpeechFailed());
      expect(find.text('Reading stopped. Try again.'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      await say(tester, engine, const SpeechFailed(network: true));
      expect(
        find.text("Needs internet. Try again when you're online."),
        findsOneWidget,
      );
    });
  });

  group('D2 following and leaving', () {
    testWidgets('the text follows the block being read', (tester) async {
      final engine = await open(tester);
      await choose(tester, const StartFromScope(PageTarget(8)));
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      await tester.pumpAndSettle();
      expect(find.text(filler(82)).hitTestable(), findsOneWidget);
    });

    testWidgets("scrolling away offers to go back to where it's reading", (
      tester,
    ) async {
      final engine = await open(tester);
      await choose(tester, const StartFromScope(PageTarget(8)));
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(filler(82)).hitTestable(), findsNothing);
      expect(find.text("Back to where it's reading"), findsOneWidget);
      // Reading moves on: the text stays where the user put it.
      await say(tester, engine, const SpeechDone());
      await say(tester, engine, const SpeechStarted());
      expect(find.text(filler(83)).hitTestable(), findsNothing);
      await tester.tap(find.text("Back to where it's reading"));
      await tester.pumpAndSettle();
      expect(find.text(filler(83)).hitTestable(), findsOneWidget);
      expect(find.text("Back to where it's reading"), findsNothing);
    });

    testWidgets('another tab stops reading', (tester) async {
      final engine = await open(tester);
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      final stops = engine.stops;
      await tapTab(tester, 'Library');
      expect(engine.stops, stops + 1);
      expect(
        container(tester).read(readingProvider).status,
        ReadingStatus.idle,
      );
    });

    testWidgets('Back from the preview stops reading', (tester) async {
      final engine = await open(tester);
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      await say(tester, engine, const SpeechStarted());
      final stops = engine.stops;
      await tester.pageBack();
      await tester.pumpAndSettle();
      await files(tester);
      expect(engine.stops, greaterThan(stops));
    });
  });
}
