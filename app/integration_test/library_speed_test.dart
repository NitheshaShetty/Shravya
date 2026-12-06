// ST-18 F2: a start with 200 documents in the library, on a phone.
// Run with tool/nord_library_speed.sh (profile mode). Plan 4: under 1 s.
//
// One PDF is imported the normal way; its folder is then copied 199 times
// (each copy with its own id, title and dates). The test times what a start
// does with them: reading the library from disk (`load`, as `main` does),
// the app's first frame, the Library tab's first frame, and the visible
// rows' section lines. Then it scrolls to the end and counts slow frames.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/document_picker.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/library/library_view.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/theme/theme_choice.dart';

class _Picker implements DocumentPicker {
  _Picker(this.file);
  final PickedFile file;
  @override
  Future<PickedFile?> pick() async => file;
}

const copies = 199;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a start with 200 documents', (tester) async {
    final files = '${(await getExternalStorageDirectory())!.path}/st18';
    final store = await ImportStore.open();
    await store.cleanUp();
    await store.forget();

    // 1. One document, imported the normal way.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          importStoreProvider.overrideWithValue(store),
          librarySortStoreProvider.overrideWithValue(MemoryLibrarySortStore()),
          documentPickerProvider.overrideWithValue(
            _Picker(PickedFile('doc.pdf', '$files/doc.pdf')),
          ),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    var c = ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));
    if (find.text('Choose a file').evaluate().isEmpty) {
      // ignore: avoid_print
      print(
        'ST-18 F2 on screen: ${[for (final e in find.byType(Text).evaluate()) (e.widget as Text).data]}',
      );
    }
    await tester.tap(find.text('Choose a file'));
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportChecked,
    );
    await tester.tap(find.text('Continue'));
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportReady,
      timeout: const Duration(minutes: 3),
    );
    final id = (c.read(importControllerProvider) as ImportReady).info.id!;
    await _until(tester, () => store.folder(id).itemFile.existsSync());
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    // 2. 199 copies, each with its own id, title and dates.
    final source = store.folder(id);
    final ready = (await source.readReady())!;
    final info = (await source.readItem())!;
    final now = DateTime.now();
    for (var i = 1; i <= copies; i++) {
      final copyId = 'copy${i.toString().padLeft(3, '0')}';
      final f = store.folder(copyId);
      await _copy(source.dir, f.dir);
      await f.writeReady(
        ImportReady(
          ImportInfo(
            name: 'Copy $i.pdf',
            sizeBytes: ready.info.sizeBytes,
            type: ready.info.type,
            id: copyId,
          ),
          ready.pages,
          ready.sections,
          ready.note,
          ready.spokenWords,
        ),
      );
      await f.writeItem(
        ItemInfo(
          added: now.subtract(Duration(hours: i)),
          pages: info.pages,
          pageKind: info.pageKind,
          mapTitle: info.mapTitle,
          language: info.language,
          title: 'Document $i',
          favourite: i % 7 == 0,
          lastPlayed: i.isEven ? now.subtract(Duration(minutes: i)) : null,
        ),
      );
    }

    // 3. The start, timed.
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => frames.addAll(t);

    final loadClock = Stopwatch()..start();
    final library = await store.load();
    loadClock.stop();
    expect(library.items, hasLength(copies + 1));

    final firstFrame = Stopwatch()..start();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          importStoreProvider.overrideWithValue(store),
          keptDocumentProvider.overrideWithValue(library.open),
          startLibraryProvider.overrideWithValue(library.items),
          librarySortStoreProvider.overrideWithValue(MemoryLibrarySortStore()),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pump();
    firstFrame.stop();
    await tester.pumpAndSettle();
    c = ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

    final tab = Stopwatch()..start();
    await tester.tap(find.text('Library').last);
    await _until(
      tester,
      () => find.byType(LibraryItemCard).evaluate().isNotEmpty,
      step: Duration.zero,
    );
    tab.stop();
    final shown = [
      for (final e in find.byType(LibraryItemCard).evaluate())
        (e.widget as LibraryItemCard).item.id,
    ];
    final lines = Stopwatch()..start();
    await _until(
      tester,
      () => shown.every((id) => c.read(libraryFactsProvider(id)).hasValue),
      step: Duration.zero,
    );
    lines.stop();

    // Scroll to the end, counting frames.
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    final list = find.byType(Scrollable).hitTestable().first;
    for (var i = 0; i < 40; i++) {
      await tester.fling(list, const Offset(0, -900), 3000);
      await tester.pumpAndSettle();
    }
    await tester.pump(const Duration(seconds: 1));
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    final atEnd = find.textContaining('on this phone').evaluate().isNotEmpty;

    final build = [for (final f in frames) f.buildDuration.inMicroseconds]
      ..sort();
    final raster = [for (final f in frames) f.rasterDuration.inMicroseconds]
      ..sort();
    int p95(List<int> v) => v.isEmpty ? 0 : v[(v.length * 0.95).floor()];
    final result = {
      'items': library.items.length,
      'loadMs': loadClock.elapsedMilliseconds,
      'firstFrameMs': firstFrame.elapsedMilliseconds,
      'startMs': loadClock.elapsedMilliseconds + firstFrame.elapsedMilliseconds,
      'libraryTabMs': tab.elapsedMilliseconds,
      'visibleRows': shown.length,
      'visibleLinesMs': lines.elapsedMilliseconds,
      'scrollFrames': frames.length,
      'scrolledToEnd': atEnd,
      'buildP95Us': p95(build),
      'rasterP95Us': p95(raster),
      'framesOver16ms': frames
          .where((f) => f.totalSpan > const Duration(milliseconds: 16))
          .length,
    };
    binding.reportData = result;
    // ignore: avoid_print
    print('ST-18 F2 ${jsonEncode(result)}');

    await tester.pumpWidget(const SizedBox());
    await store.cleanUp();
    await store.forget();
  });
}

Future<void> _copy(Directory from, Directory to) async {
  await to.create(recursive: true);
  await for (final e in from.list(recursive: true)) {
    final rel = p.relative(e.path, from: from.path);
    if (e is Directory) {
      await Directory(p.join(to.path, rel)).create(recursive: true);
    } else if (e is File) {
      await Directory(p.dirname(p.join(to.path, rel))).create(recursive: true);
      await e.copy(p.join(to.path, rel));
    }
  }
}

Future<void> _until(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 30),
  Duration step = const Duration(milliseconds: 50),
}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('Timed out');
    await tester.pump(step);
  }
}
