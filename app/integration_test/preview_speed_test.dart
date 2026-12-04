// ST-10 E3: speed of the preview on the largest corpus PDF, on a phone.
// Run with tool/nord_preview_speed.sh (profile mode). Spec 6:
// first page < 1 s; 95% of frames < 16 ms; memory < 150 MB more than at start.
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/document_picker.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

class _Picker implements DocumentPicker {
  _Picker(this.file);
  final PickedFile file;
  @override
  Future<PickedFile?> pick() async => file;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('preview speed on the largest corpus PDF', (tester) async {
    final files = '${(await getExternalStorageDirectory())!.path}/st10';
    final store = await ImportStore.open();
    await store.cleanUp();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          importStoreProvider.overrideWithValue(store),
          documentPickerProvider.overrideWithValue(
            _Picker(PickedFile('large.pdf', '$files/large.pdf')),
          ),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShravyaApp)),
    );

    await tester.tap(find.text('Choose a file'));
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportChecked,
    );
    await tester.tap(find.text('Continue'));

    // First page: from the end of reading to page 1's text on screen.
    final ready = Stopwatch();
    c.listen(importControllerProvider, (_, next) {
      if (next is ImportReady && !ready.isRunning) ready.start();
    });
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportReady,
      timeout: const Duration(minutes: 5),
    );
    await _until(tester, () {
      final doc = c.read(previewDocumentProvider).value;
      return doc != null && doc.page(1) is PageBlocks;
    });
    await tester.pump();
    ready.stop();
    final doc = c.read(previewDocumentProvider).value!;
    final pages = doc.pageCount;

    // Frames and memory while flinging down through the whole document.
    final startRss = ProcessInfo.currentRss;
    var maxRss = startRss;
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => frames.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

    final list = find.byType(SuperListView);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    var flings = 0;
    while (position.pixels < position.maxScrollExtent - 1 && flings < 400) {
      await tester.fling(list, const Offset(0, -600), 6000);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final rss = ProcessInfo.currentRss;
      if (rss > maxRss) maxRss = rss;
      flings++;
    }
    await tester.pump(const Duration(seconds: 2));
    SchedulerBinding.instance.removeTimingsCallback(onTimings);

    final ms = [for (final f in frames) f.totalSpan.inMicroseconds / 1000]
      ..sort();
    final p95 = ms.isEmpty ? 0.0 : ms[(ms.length * 0.95).floor() - 1];
    double p95Of(Iterable<double> v) {
      final l = v.toList()..sort();
      return l.isEmpty ? 0 : l[(l.length * 0.95).floor() - 1];
    }

    final buildP95 = p95Of(
      frames.map((f) => f.buildDuration.inMicroseconds / 1000),
    );
    final rasterP95 = p95Of(
      frames.map((f) => f.rasterDuration.inMicroseconds / 1000),
    );
    final extraMb = (maxRss - startRss) / (1024 * 1024);
    final result = {
      'pages': pages,
      'flings': flings,
      'frames': ms.length,
      'firstPageMs': ready.elapsedMilliseconds,
      'p95FrameMs': p95,
      'p95BuildMs': buildP95,
      'p95RasterMs': rasterP95,
      'worstMs': ms.isEmpty ? 0 : ms.last,
      'over16msShare':
          ms.where((m) => m >= 16).length / (ms.isEmpty ? 1 : ms.length),
      'extraMemoryMb': extraMb,
      'reachedEnd': position.pixels >= position.maxScrollExtent - 1,
    };
    binding.reportData = {'st10_e3': result};
    debugPrint('ST-10 E3 $result');

    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(milliseconds: 500));

    expect(ready.elapsed, lessThan(const Duration(seconds: 1)));
    // Flutter's usual measure: a frame is slow when building or drawing it
    // takes over 16 ms. The full span (with the wait between them) is only
    // reported (decided 2026-12-04).
    expect(buildP95, lessThan(16));
    expect(rasterP95, lessThan(16));
    expect(extraMb, lessThan(150));
    expect(result['reachedEnd'], isTrue);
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
