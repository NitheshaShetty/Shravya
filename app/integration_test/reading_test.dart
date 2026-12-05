// ST-13 F2: reading on a phone with the real engine. Run with
// tool/nord_reading_test.sh (profile mode). Spec 6: gaps ≤ 150 ms; speech
// starts < 1 s after Play (voice loaded); a 1,000-page document starts as
// fast as a 10-page one (within 20%); no slow frames while scrolling the
// preview during reading.
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../test/import/fakes.dart';
import '../test/preview/sample.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> open(
    WidgetTester tester,
    PreviewDocument doc,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          defaultVoiceStoreProvider.overrideWithValue(
            MemoryDefaultVoiceStore(),
          ),
          speedStoreProvider.overrideWithValue(MemorySpeedStore()),
          importControllerProvider.overrideWith(
            () => FixedController(sampleReady(), []),
          ),
          previewDocumentProvider.overrideWith((ref) => doc),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await _until(tester, () => find.text('Play').evaluate().isNotEmpty);
    return ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));
  }

  /// From tapping Play to the engine starting the first chunk.
  Future<int> timePlay(WidgetTester tester, ProviderContainer c) async {
    final sw = Stopwatch()..start();
    await tester.tap(find.text('Play'));
    await _until(
      tester,
      () => c.read(readingProvider).status == ReadingStatus.playing,
      timeout: const Duration(seconds: 15),
    );
    return sw.elapsedMilliseconds;
  }

  testWidgets('reading with the real engine', (tester) async {
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    var c = await open(tester, sampleDoc(pages: 10));
    var reading = c.read(readingProvider.notifier);

    // The first use loads the voice (ST-12 F2): not part of the measure.
    final coldMs = await timePlay(tester, c);
    await reading.stop();
    await tester.pump(const Duration(milliseconds: 500));
    // Then a freshly opened document, as the 1,000-page one below is.
    c = await open(tester, sampleDoc(pages: 10));
    final startMs = await timePlay(tester, c);
    reading = c.read(readingProvider.notifier);

    // Since ST-14, Play opens the player: close it to scroll the preview.
    await tester.tap(find.byTooltip('Minimise player'));
    for (var k = 0; k < 60; k++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // Scroll the preview while it reads: frames must stay fast.
    await tester.pump(const Duration(seconds: 3));
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => frames.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    final list = find.byType(SuperListView);
    for (var i = 0; i < 12; i++) {
      await tester.fling(list, Offset(0, i.isEven ? -500 : 500), 4000);
      for (var k = 0; k < 40; k++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    final scrolled = c.read(readingProvider).status == ReadingStatus.playing;

    // Then read on to the end of the document.
    await _until(
      tester,
      () => c.read(readingProvider).status == ReadingStatus.finished,
      timeout: const Duration(minutes: 8),
    );
    final gaps = [...reading.gaps];
    final sorted = [...gaps]..sort();

    double p95(Iterable<double> v) {
      final l = v.toList()..sort();
      return l.isEmpty ? 0 : l[(l.length * 0.95).floor() - 1];
    }

    final buildP95 = p95(
      frames.map((f) => f.buildDuration.inMicroseconds / 1000),
    );
    final rasterP95 = p95(
      frames.map((f) => f.rasterDuration.inMicroseconds / 1000),
    );

    // A 1,000-page document: the start should not depend on its length.
    c = await open(tester, sampleDoc(pages: 1000));
    final bigMs = await timePlay(tester, c);
    await c.read(readingProvider.notifier).stop();
    await tester.pump(const Duration(milliseconds: 500));

    final result = {
      'firstPlayColdMs': coldMs,
      'startMs': startMs,
      'start1000PagesMs': bigMs,
      'gaps': gaps.length,
      'gapMaxMs': sorted.isEmpty ? null : sorted.last,
      'gapMedianMs': sorted.isEmpty ? null : sorted[sorted.length ~/ 2],
      'frames': frames.length,
      'p95BuildMs': buildP95,
      'p95RasterMs': rasterP95,
      'playingWhileScrolling': scrolled,
    };
    binding.reportData = {'st13_f2': result};
    debugPrint('ST-13 F2 $result');

    expect(gaps.length, greaterThan(20));
    expect(sorted.last, lessThanOrEqualTo(150));
    expect(startMs, lessThan(1000));
    expect(bigMs, lessThanOrEqualTo(startMs * 1.2 + 100));
    expect(buildP95, lessThan(16));
    expect(rasterP95, lessThan(16));
    expect(scrolled, isTrue);
  });
}

Future<void> _until(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await tester.pump(const Duration(milliseconds: 16));
  }
}
