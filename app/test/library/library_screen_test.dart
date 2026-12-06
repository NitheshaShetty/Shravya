// ST-18 C1: the Library tab (plan 3.5, spec 4.3, 4.4): header and sort,
// search, chips, the list, the empty states, the storage line, the
// Processing row, and tapping an item.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_screen.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/library/library_view.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import 'library_view_test.dart' show items, make;

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('libscreen_'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows: a file may still be held.
    }
  });

  /// The app on the Library tab with [list]; [open] is the open document.
  Future<MemoryLibrarySortStore> pumpLibrary(
    WidgetTester tester, {
    List<LibraryItem>? list,
    String? open = 'd',
    ImportState import = const ImportIdle(),
    List<String>? calls,
    List<Override> extra = const [],
  }) async {
    final l = list ?? items;
    final sorts = MemoryLibrarySortStore();
    final openItem = l.where((i) => i.id == open).firstOrNull;
    await pumpApp(
      tester,
      overrides: [
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        startLibraryProvider.overrideWithValue(l),
        librarySortStoreProvider.overrideWithValue(sorts),
        ...fixedImport(import, calls),
        if (import is! ImportReady)
          keptDocumentProvider.overrideWithValue(openItem?.document),
        ...extra,
      ],
    );
    await tapTab(tester, 'Library');
    return sorts;
  }

  /// A filter chip (a card may say "Completed" too).
  Finder chip(String name) => find.descendant(
    of: find.byType(SingleChildScrollView),
    matching: find.text(name),
  );

  List<String> shownIds(WidgetTester tester) => [
    for (final c in tester.widgetList<LibraryItemCard>(
      find.byType(LibraryItemCard),
    ))
      c.item.id,
  ];

  testWidgets('the items, recently played first; Open and the star', (
    tester,
  ) async {
    setPhone(tester, size: const Size(390, 2000));
    await pumpLibrary(tester);
    expect(find.text('Recently played'), findsOneWidget);
    expect(find.text('Search your documents'), findsOneWidget);
    for (final name in ['All', 'Processing', 'Completed', 'Favorites']) {
      expect(chip(name), findsOneWidget);
    }
    expect(shownIds(tester), ['c', 'a', 'e', 'd', 'b']);
    // "Open" on the open one only.
    expect(find.text('Open'), findsOneWidget);
    final openCard = find.ancestor(
      of: find.text('Open'),
      matching: find.byType(LibraryItemCard),
    );
    expect(tester.widget<LibraryItemCard>(openCard).item.id, 'd');
    // Two favourites, two stars.
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
  });

  testWidgets('the sort menu changes the order and keeps the choice', (
    tester,
  ) async {
    setPhone(tester, size: const Size(390, 2000));
    final sorts = await pumpLibrary(tester);
    expect(find.bySemanticsLabel('Sort: Recently played'), findsOneWidget);
    await tester.tap(find.text('Recently played'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently added').last);
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['e', 'd', 'c', 'b', 'a']);
    expect(find.text('Recently added'), findsOneWidget);
    expect(sorts.saved, LibrarySort.added);
  });

  testWidgets('search filters as you type; the clear button empties it', (
    tester,
  ) async {
    setPhone(tester, size: const Size(390, 2000));
    await pumpLibrary(tester);
    expect(find.byTooltip('Clear search'), findsNothing);
    await tester.enterText(find.byType(TextField), 'resume');
    await tester.pump();
    expect(shownIds(tester), ['a']);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(shownIds(tester), hasLength(5));
    expect(find.byTooltip('Clear search'), findsNothing);
  });

  testWidgets('a chip filters; one is chosen at a time', (tester) async {
    setPhone(tester, size: const Size(390, 2000));
    await pumpLibrary(tester);
    bool chosen(String name) => tester
        .getSemantics(find.text(name))
        .flagsCollection
        .isSelected
        .toBoolOrNull()!;
    expect(chosen('All'), isTrue);
    await tester.tap(chip('Favorites'));
    await tester.pump();
    expect(shownIds(tester), ['c', 'b']);
    expect(chosen('Favorites'), isTrue);
    expect(chosen('All'), isFalse);
    await tester.tap(chip('Completed'));
    await tester.pump();
    expect(shownIds(tester), ['a', 'e']);
  });

  testWidgets('nothing matches: the message, and Show all clears both', (
    tester,
  ) async {
    setPhone(tester, size: const Size(390, 2000));
    await pumpLibrary(tester);
    await tester.tap(chip('Favorites'));
    await tester.enterText(find.byType(TextField), 'notes');
    await tester.pump();
    expect(shownIds(tester), isEmpty);
    expect(find.text('No documents match'), findsOneWidget);
    await tester.tap(find.text('Show all'));
    await tester.pump();
    expect(shownIds(tester), hasLength(5));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(find.text('No documents match'), findsNothing);
  });

  testWidgets('an empty library: the message and Choose a file, no filters', (
    tester,
  ) async {
    final calls = <String>[];
    await pumpLibrary(tester, list: const [], open: null, calls: calls);
    expect(find.text('Your documents will appear here'), findsOneWidget);
    expect(chip('All'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('on this phone'), findsNothing);
    await tester.tap(find.text('Choose a file'));
    await tester.pump();
    expect(calls, ['pickFile']);
  });

  testWidgets('the storage line: count and size', (tester) async {
    setPhone(tester, size: const Size(390, 2000));
    LibraryItem sized(String id, int mb) {
      final i = make(id, added: 1);
      return LibraryItem(
        ready: i.ready,
        info: i.info,
        sizeBytes: mb * 1024 * 1024,
      );
    }

    await pumpLibrary(tester, list: [sized('x', 30), sized('y', 8)]);
    expect(find.text('2 documents · 38 MB on this phone'), findsOneWidget);
  });

  group('the import being read', () {
    const reading = ImportReading(
      ImportInfo(name: 'Annual report.pdf', sizeBytes: 9, type: DocType.pdf),
      page: 12,
      pageCount: 120,
    );

    testWidgets('a row under All and Processing; it opens the import', (
      tester,
    ) async {
      setPhone(tester, size: const Size(390, 2000));
      await pumpLibrary(tester, import: reading);
      expect(find.byType(ProcessingCard), findsOneWidget);
      expect(find.text('Reading the document… page 12 of 120'), findsOneWidget);
      await tester.tap(chip('Favorites'));
      await tester.pump();
      expect(find.byType(ProcessingCard), findsNothing);
      await tester.tap(chip('Processing'));
      await tester.pump();
      expect(find.byType(ProcessingCard), findsOneWidget);
      expect(shownIds(tester), isEmpty);
      expect(find.text('No documents match'), findsNothing);
      await tester.tap(find.byType(ProcessingCard));
      await settle(tester); // The busy spinner never stops.
      expect(find.byType(ImportScreen), findsOneWidget);
    });

    testWidgets('an empty library still shows it', (tester) async {
      await pumpLibrary(tester, list: const [], open: null, import: reading);
      expect(find.byType(ProcessingCard), findsOneWidget);
      expect(find.text('Your documents will appear here'), findsNothing);
    });
  });

  group('tapping an item', () {
    /// The sample's folder on disk, as a library item.
    Future<LibraryItem> sampleFolder() async {
      final store = ImportStore(tmp);
      final f = await store.create(sampleInfo.id!);
      await f.manifest.writeAsString(jsonEncode({}));
      await f.writeReady(sampleReady());
      final info = ItemInfo(
        added: DateTime.utc(2026, 12, 1),
        pages: 12,
        pageKind: PageKind.pdf,
      );
      await f.writeItem(info);
      return LibraryItem(ready: sampleReady(), info: info);
    }

    testWidgets('opens it in the preview', (tester) async {
      setPhone(tester, size: const Size(390, 2000));
      final sample = (await tester.runAsync(sampleFolder))!;
      await pumpLibrary(
        tester,
        list: [sample, ...items],
        extra: [previewDocumentProvider.overrideWith((ref) => sampleDoc())],
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey(sampleInfo.id!)));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.byType(PreviewScreen), findsOneWidget);
      final open = ProviderScope.containerOf(
        tester.element(find.byType(PreviewScreen)),
      ).read(openDocumentProvider);
      expect(open?.id, sampleInfo.id);
    });

    testWidgets("files gone: can't be opened; Delete removes it", (
      tester,
    ) async {
      setPhone(tester, size: const Size(390, 2000));
      await pumpLibrary(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('b')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(
        find.text("This document can't be opened. Delete it?"),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(shownIds(tester), contains('b'));

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('b')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(shownIds(tester), isNot(contains('b')));
    });
  });

  testWidgets('200 items: only what shows is built', (tester) async {
    final many = [for (var i = 0; i < 200; i++) make('m$i', added: 1)];
    await pumpLibrary(tester, list: many, open: null);
    expect(
      tester.widgetList(find.byType(LibraryItemCard)).length,
      lessThan(20),
    );
    expect(find.text('200 documents · 0 KB on this phone'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('200 documents'),
      2000,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('200 documents'), findsOneWidget);
  });
}
