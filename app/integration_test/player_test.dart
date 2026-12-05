// ST-14 E2: the player on a phone with the real engine. Run with
// tool/nord_player_test.sh (profile mode). Spec 6: frames under 16 ms with
// the wave moving and with the text following; Back 15 and Forward 15 at
// 1x move 10 to 20 seconds of speech (measured with the voice's own rate).
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/player/jumps.dart';
import 'package:shravya/src/player/player_actions.dart';
import 'package:shravya/src/player/player_view.dart';
import 'package:shravya/src/player/text_walker.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/reading/speed.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../test/import/fakes.dart';
import '../test/preview/sample.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the player with the real engine', (tester) async {
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    final doc = sampleDoc(pages: 10);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          defaultVoiceStoreProvider.overrideWithValue(
            MemoryDefaultVoiceStore(),
          ),
          speedStoreProvider.overrideWithValue(MemorySpeedStore()),
          playerViewStoreProvider.overrideWithValue(MemoryPlayerViewStore()),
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
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShravyaApp)),
    );
    final walker = TextWalker(PreviewChunkSource(doc), doc.pageCount);
    ReadingState state() => c.read(readingProvider);

    // Play opens the player, in Wave.
    await tester.tap(find.text('Play'));
    await _until(
      tester,
      () => state().status == ReadingStatus.playing,
      timeout: const Duration(seconds: 15),
    );
    final start = state().position!;
    final from = (await walker.page(start.page)).stops.first;

    // Frames with the wave moving.
    final waveFrames = await _frames(tester, const Duration(seconds: 6));
    // Then the Text view, following the reading.
    c.read(playerViewProvider.notifier).set(PlayerView.text);
    // The switch itself is not part of the measure: following is.
    await tester.pump(const Duration(seconds: 1));
    final textFrames = await _frames(tester, const Duration(seconds: 10));

    // The voice's own rate: characters read per second so far.
    final sw = Stopwatch()..start();
    final p0 = state().position!;
    await tester.pump(const Duration(seconds: 12));
    final p1 = state().position!;
    final secs = sw.elapsedMilliseconds / 1000;
    final p0Stop = Stop(
      block: p0.block,
      offset: p0.offset,
      page: p0.page,
      section: p0.section,
      at: 0,
    );
    final read = await _between(walker, p0Stop, p1, p0);
    final rate = read / secs;

    // Forward 15 and Back 15, each measured in the voice's seconds.
    Future<double> jump(Jump j) async {
      await _until(tester, () => state().status == ReadingStatus.playing);
      final before = state().position!;
      c.read(playerActionsProvider.notifier).tap(j);
      await _until(
        tester,
        () =>
            c.read(playerActionsProvider) == null &&
            state().position != null &&
            state().position != before &&
            state().status != ReadingStatus.playing,
        timeout: const Duration(seconds: 5),
      );
      final after = state().position!;
      final (a, b) = j == Jump.forward ? (before, after) : (after, before);
      final aStop = Stop(
        block: a.block,
        offset: a.offset,
        page: a.page,
        section: a.section,
        at: 0,
      );
      final chars = await _between(walker, aStop, b, a);
      await _until(
        tester,
        () => state().status == ReadingStatus.playing,
        timeout: const Duration(seconds: 10),
      );
      return chars / rate;
    }

    final forwardS = await jump(Jump.forward);
    await tester.pump(const Duration(seconds: 3));
    final backS = await jump(Jump.back);
    await c.read(readingProvider.notifier).stop();
    await tester.pump(const Duration(milliseconds: 500));

    double p95(List<FrameTiming> f, Duration Function(FrameTiming) d) {
      final l = f.map((t) => d(t).inMicroseconds / 1000).toList()..sort();
      return l.isEmpty ? 0 : l[(l.length * 0.95).floor() - 1];
    }

    final result = {
      'startBlock': from.block,
      'waveFrames': waveFrames.length,
      'waveP95BuildMs': p95(waveFrames, (t) => t.buildDuration),
      'waveP95RasterMs': p95(waveFrames, (t) => t.rasterDuration),
      'textFrames': textFrames.length,
      'textP95BuildMs': p95(textFrames, (t) => t.buildDuration),
      'textP95RasterMs': p95(textFrames, (t) => t.rasterDuration),
      'voiceCharsPerSecond': double.parse(rate.toStringAsFixed(1)),
      'forward15Seconds': double.parse(forwardS.toStringAsFixed(1)),
      'back15Seconds': double.parse(backS.toStringAsFixed(1)),
      'skipChars1x': charsFor(skipSeconds, 1),
    };
    binding.reportData = {'st14_e2': result};
    debugPrint('ST-14 E2 $result');

    expect(waveFrames.length, greaterThan(100));
    expect(p95(waveFrames, (t) => t.buildDuration), lessThan(16));
    expect(p95(waveFrames, (t) => t.rasterDuration), lessThan(16));
    expect(p95(textFrames, (t) => t.buildDuration), lessThan(16));
    expect(p95(textFrames, (t) => t.rasterDuration), lessThan(16));
    expect(forwardS, inInclusiveRange(10, 20));
    expect(backS, inInclusiveRange(10, 20));
  });
}

/// Frame timings over [d], pumping as the screen does.
Future<List<FrameTiming>> _frames(WidgetTester tester, Duration d) async {
  final frames = <FrameTiming>[];
  void onTimings(List<FrameTiming> t) => frames.addAll(t);
  SchedulerBinding.instance.addTimingsCallback(onTimings);
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  SchedulerBinding.instance.removeTimingsCallback(onTimings);
  return frames;
}

/// Spoken characters from [from] (at [fromPos]) to [to].
Future<int> _between(
  TextWalker walker,
  Stop from,
  Position to,
  Position fromPos,
) async {
  // Place [from] on its page, then count to [to].
  final page = await walker.page(fromPos.page);
  var at = 0;
  for (final s in page.stops) {
    if (compareAt(s.block, s.offset, fromPos.block, fromPos.offset) > 0) break;
    at = s.at + (s.block == fromPos.block ? fromPos.offset - s.offset : 0);
  }
  final placed = Stop(
    block: from.block,
    offset: from.offset,
    page: from.page,
    section: from.section,
    at: at,
  );
  return charsBetween(
    walker,
    placed,
    block: to.block,
    offset: to.offset,
    cap: 1 << 30,
  );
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
