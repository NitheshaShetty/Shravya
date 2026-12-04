// ST-09 G3 on a phone: real picker result, real store, real reading.
// Run with tool/nord_import_test.sh, which first copies the test files to
// the app's own folder on the phone (Android/data/app.shravya/files/st09).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/import/document_picker.dart';
import 'package:shravya/src/import/document_reader.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya_extract/shravya_extract.dart';

class _Picker implements DocumentPicker {
  PickedFile? next;
  @override
  Future<PickedFile?> pick() async => next;
}

/// The real reader, noting when each read ends.
class _TimedReader implements DocumentReader {
  final _real = ExtractorDocumentReader();
  DateTime? lastEnd;

  @override
  Future<ExtractionResult> read(
    DocType type,
    ExtractionInput input,
    ExtractionSink sink, {
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    try {
      return await _real.read(
        type,
        input,
        sink,
        cancel: cancel,
        onProgress: onProgress,
      );
    } finally {
      lastEnd = DateTime.now();
    }
  }

  @override
  Future<void> close() => _real.close();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String files;
  late ImportStore store;
  final picker = _Picker();
  final reader = _TimedReader();

  setUpAll(() async {
    files = '${(await getExternalStorageDirectory())!.path}/st09';
    store = await ImportStore.open();
    await store.cleanUp();
  });

  Future<ProviderContainer> start(WidgetTester tester, String name) async {
    picker.next = PickedFile(name, '$files/$name');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeChoiceStoreProvider.overrideWithValue(MemoryThemeChoiceStore()),
          importStoreProvider.overrideWithValue(store),
          documentPickerProvider.overrideWithValue(picker),
          documentReaderProvider.overrideWithValue(reader),
        ],
        child: const ShravyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a file'));
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ShravyaApp)),
    );
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportChecked,
    );
    return c;
  }

  testWidgets('a corpus PDF reads to the preview (ST-10)', (tester) async {
    final c = await start(tester, 'paper.pdf');
    await tester.tap(find.text('Continue'));
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportReady,
      timeout: const Duration(minutes: 1),
    );
    final id = (c.read(importControllerProvider) as ImportReady).info.id!;
    expect(store.folder(id).manifest.existsSync(), isTrue);
    await _until(tester, () => find.text('Page 1').evaluate().isNotEmpty);
    expect(find.text('Show skipped text'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await _until(tester, () => !store.folder(id).dir.existsSync());
  });

  testWidgets('a locked PDF says Protected file', (tester) async {
    final c = await start(tester, 'locked.pdf');
    await tester.tap(find.text('Continue'));
    await _until(
      tester,
      () => c.read(importControllerProvider) is ImportProblem,
    );
    expect(find.text('Protected file'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('Cancel on the largest corpus PDF stops within 1 s', (
    tester,
  ) async {
    final c = await start(tester, 'large.pdf');
    final id = (c.read(importControllerProvider) as ImportChecked).info.id!;
    reader.lastEnd = null;
    await tester.tap(find.text('Continue'));
    await _until(tester, () {
      final s = c.read(importControllerProvider);
      return s is ImportReading && s.page >= 3;
    }, timeout: const Duration(minutes: 1));
    final tapped = DateTime.now();
    await tester.tap(find.text('Cancel'));
    await _until(tester, () => reader.lastEnd != null);
    final took = reader.lastEnd!.difference(tapped);
    debugPrint('ST-09 G3 cancel took ${took.inMilliseconds} ms');
    expect(took, lessThan(const Duration(seconds: 1)));
    expect(c.read(importControllerProvider), isA<ImportChecked>());
    expect(store.folder(id).chunks.existsSync(), isFalse);
    await tester.tap(find.text('Remove'));
    await tester.pump(const Duration(milliseconds: 300));
  });

  test('quick checks on a 50 MB file take under 1 s', () async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/fifty.pdf');
    f.openSync(mode: FileMode.write)
      ..writeFromSync('%PDF-1.7\n'.codeUnits)
      ..setPositionSync(50 * 1024 * 1024 - 1)
      ..writeByteSync(0)
      ..closeSync();
    final watch = Stopwatch()..start();
    final r = quickCheck(f.path);
    watch.stop();
    debugPrint('ST-09 G3 quick check took ${watch.elapsedMilliseconds} ms');
    expect(r, isA<QuickCheckOk>());
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    f.deleteSync();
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
    await tester.pump(const Duration(milliseconds: 50));
  }
}
