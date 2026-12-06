// ST-18 D2: Favourite and Delete from the item menu (spec 4.5.3, 4.5.4,
// 7): the toggle and its message, the confirmation, the open item, and a
// delete that can't remove every file.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/home/continue_card.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/router.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../home/continue_card_test.dart' show aditi, keptSample;
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

ItemInfo infoOf(String title) => ItemInfo(
  added: DateTime(2026, 12, 1),
  pages: 12,
  pageKind: PageKind.pdf,
  mapTitle: title,
);

final otherReady = ImportReady(
  const ImportInfo(
    name: 'Notes.pdf',
    sizeBytes: 10,
    type: DocType.pdf,
    id: 'other',
  ),
  12,
  0,
  null,
  100,
);

void main() {
  late Directory tmp;
  late ImportStore store;
  late List<LibraryItem> items;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('favdel_');
    store = ImportStore(tmp);
    Future<LibraryItem> folder(ImportReady ready, String title) async {
      final f = await store.create(ready.info.id!);
      await f.manifest.writeAsString(jsonEncode({}));
      await f.writeReady(ready);
      await f.writeItem(infoOf(title));
      return LibraryItem(ready: ready, info: infoOf(title));
    }

    items = [
      await folder(sampleReady(), 'Q3 Product Spec'),
      await folder(otherReady, 'Notes'),
    ];
    await store.keep(sampleInfo.id!);
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write may still hold a file.
    }
  });

  Future<void> files(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  late FakeEngine engine;

  Future<void> pumpHome(WidgetTester tester) async {
    engine = FakeEngine([aditi]);
    setPhone(tester, size: const Size(390, 1400));
    await pumpApp(
      tester,
      engine: engine,
      overrides: [
        ...keptSample(tmp),
        startLibraryProvider.overrideWithValue(items),
        libraryFactsProvider.overrideWith(
          (ref, id) async => const LibraryFacts(),
        ),
      ],
    );
    await files(tester);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String title, String action) async {
    await tester.tap(find.byTooltip('More options for $title'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action).last);
    await tester.pumpAndSettle();
    await files(tester);
    await tester.pumpAndSettle();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

  List<String> shown(WidgetTester tester) => [
    for (final c in tester.widgetList<LibraryItemCard>(
      find.byType(LibraryItemCard),
    ))
      c.item.id,
  ];

  Finder star(String id) => find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.byIcon(Icons.star_rounded),
  );

  group('favourite', () {
    testWidgets('on, with a message; then off', (tester) async {
      await pumpHome(tester);
      await tapTab(tester, 'Library');
      await menu(tester, 'Notes', 'Add to favourites');
      expect(find.text('Added to favourites'), findsOneWidget);
      expect(star('other'), findsOneWidget);
      final saved = await tester.runAsync(
        () => store.folder('other').readItem(),
      );
      expect(saved!.favourite, isTrue);

      await menu(tester, 'Notes', 'Remove from favourites');
      expect(find.text('Removed from favourites'), findsOneWidget);
      expect(star('other'), findsNothing);
    });

    testWidgets("can't be saved: the message, no star", (tester) async {
      await pumpHome(tester);
      await tapTab(tester, 'Library');
      await tester.runAsync(
        () => store.folder('other').dir.delete(recursive: true),
      );
      await menu(tester, 'Notes', 'Add to favourites');
      expect(find.text("Couldn't save the change."), findsOneWidget);
      expect(star('other'), findsNothing);
    });
  });

  group('delete', () {
    testWidgets('asks first; Cancel keeps it', (tester) async {
      await pumpHome(tester);
      await tapTab(tester, 'Library');
      await menu(tester, 'Notes', 'Delete');
      expect(find.text('Delete "Notes"?'), findsOneWidget);
      expect(
        find.text(
          'Its text, its place and its settings are removed from this phone.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(shown(tester), contains('other'));
      expect(store.folder('other').dir.existsSync(), isTrue);
    });

    testWidgets('Delete removes it and its files', (tester) async {
      await pumpHome(tester);
      await tapTab(tester, 'Library');
      await menu(tester, 'Notes', 'Delete');
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await files(tester);
      await tester.pumpAndSettle();
      expect(shown(tester), [sampleInfo.id]);
      expect(store.folder('other').dir.existsSync(), isFalse);
      // The open document is still open.
      expect(container(tester).read(openDocumentProvider)?.id, sampleInfo.id);
    });

    testWidgets('the open one, while reading: reading stops, Home has no card, '
        'the Library stays in front', (tester) async {
      await pumpHome(tester);
      // The preview is open on the Home tab, and reading.
      GoRouter.of(tester.element(find.byType(ContinueCard))).go(Routes.preview);
      await tester.pumpAndSettle();
      await files(tester);
      final c = container(tester);
      unawaited(c.read(readingProvider.notifier).play());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await files(tester);
      engine.say(const SpeechStarted());
      await tester.pump(const Duration(milliseconds: 50));
      expect(c.read(readingProvider).active, isTrue);

      await tapTab(tester, 'Library');
      await menu(tester, 'Q3 Product Spec', 'Delete');
      await tester.tap(find.text('Delete').last);
      await tester.pump();
      await files(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(c.read(readingProvider).active, isFalse);
      expect(c.read(openDocumentProvider), isNull);
      expect(shown(tester), ['other']);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(await tester.runAsync(store.keptId), isNull);

      await tapTab(tester, 'Home');
      expect(find.byType(PreviewScreen), findsNothing);
      expect(find.byType(ContinueCard), findsNothing);
      expect(find.text('Turn a document into audio'), findsOneWidget);
    });

    testWidgets("a file that can't be removed: the item goes anyway", (
      tester,
    ) async {
      await pumpHome(tester);
      await tapTab(tester, 'Library');
      final f = store.folder('other');
      final held = await tester.runAsync(
        () => File('${f.dir.path}/held').open(mode: FileMode.write),
      );
      await menu(tester, 'Notes', 'Delete');
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await files(tester);
      await tester.pumpAndSettle();
      expect(shown(tester), [sampleInfo.id]);
      expect(f.itemFile.existsSync(), isFalse);
      await tester.runAsync(() => held!.close());
    });
  });
}
