// ST-18 D1: Rename (spec 4.5.2, plan 3.6): the dialog, the rules, and the
// new title everywhere the title shows.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/home/continue_card.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/router.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../home/continue_card_test.dart' show aditi, keptSample;
import '../import/fakes.dart';
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

LibraryItem sampleItem({String? title}) => LibraryItem(
  ready: sampleReady(),
  info: ItemInfo(
    added: DateTime(2026, 12, 1),
    pages: 12,
    pageKind: PageKind.pdf,
    mapTitle: 'Q3 Product Spec',
    title: title,
  ),
);

void main() {
  group('the shown title', () {
    ProviderContainer make(List<LibraryItem> items, {bool open = true}) {
      final c = ProviderContainer(
        overrides: [
          ...fixedImport(open ? sampleReady() : const ImportIdle()),
          startLibraryProvider.overrideWithValue(items),
          previewDocumentProvider.overrideWith((ref) => sampleDoc()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('nothing open: none', () {
      expect(
        make([sampleItem()], open: false).read(documentTitleProvider),
        isNull,
      );
    });

    test("the library's name for it, renamed or not", () {
      expect(
        make([sampleItem()]).read(documentTitleProvider),
        'Q3 Product Spec',
      );
      final c = make([sampleItem(title: 'My spec')]);
      expect(c.read(documentTitleProvider), 'My spec');
    });

    test('a rename changes it at once', () async {
      final c = make([sampleItem()]);
      final seen = <String?>[];
      c.listen(documentTitleProvider, (_, t) => seen.add(t));
      c.read(libraryProvider.notifier).state = [sampleItem(title: 'Mine')];
      await Future<void>.delayed(Duration.zero);
      expect(seen, ['Mine']);
    });

    test('not in the library: the map title', () async {
      final c = make(const []);
      await c.read(previewDocumentProvider.future);
      expect(c.read(documentTitleProvider), 'Q3 Product Spec');
    });
  });

  group('the dialog', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('rename_');
      await Directory('${tmp.path}/sample').create();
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

    /// Waits (up to about 2 s) for the card to show [title]: the save
    /// writes item.json first, which can be slow on a CI runner.
    Future<void> shows(WidgetTester tester, String title) async {
      for (var i = 0; i < 100; i++) {
        final card = tester.widget<LibraryItemCard>(
          find.byType(LibraryItemCard),
        );
        if (card.item.title == title) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    Future<void> pumpLibrary(WidgetTester tester) async {
      setPhone(tester);
      await pumpApp(
        tester,
        engine: FakeEngine([aditi]),
        overrides: [
          ...keptSample(tmp),
          startLibraryProvider.overrideWithValue([sampleItem()]),
          libraryFactsProvider.overrideWith(
            (ref, id) async => const LibraryFacts(),
          ),
        ],
      );
      await files(tester);
      await tester.pumpAndSettle();
      await tapTab(tester, 'Library');
    }

    Future<void> openRename(WidgetTester tester) async {
      await tester.tap(find.byTooltip('More options for Q3 Product Spec'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename').last);
      await tester.pumpAndSettle();
    }

    TextField field(WidgetTester tester) => tester.widget<TextField>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
    );

    testWidgets('the title, selected; Save shows the new one everywhere', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await openRename(tester);
      final text = field(tester).controller!;
      expect(text.text, 'Q3 Product Spec');
      expect(
        text.selection,
        const TextSelection(baseOffset: 0, extentOffset: 15),
      );

      await tester.enterText(find.byType(TextField).last, '  My spec  ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await shows(tester, 'My spec');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      // The Library, saved in item.json.
      final card = tester.widget<LibraryItemCard>(find.byType(LibraryItemCard));
      expect(card.item.title, 'My spec');
      final saved = await tester.runAsync(
        () => ImportStore(tmp).folder('sample').readItem(),
      );
      expect(saved!.title, 'My spec');

      // Home's card.
      await tapTab(tester, 'Home');
      expect(
        find.descendant(
          of: find.byType(ContinueCard),
          matching: find.text('My spec'),
        ),
        findsOneWidget,
      );
      // The preview.
      GoRouter.of(tester.element(find.byType(ContinueCard))).go(Routes.preview);
      await tester.pumpAndSettle();
      await files(tester);
      expect(
        find.descendant(
          of: find.byType(PreviewScreen),
          matching: find.text('My spec'),
        ),
        findsOneWidget,
      );
      // The player.
      GoRouter.of(tester.element(find.byType(PreviewScreen)))
          .push(Routes.player);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.textContaining('My spec'),
        ),
        findsWidgets,
      );
    });

    testWidgets('an empty name is refused', (tester) async {
      await pumpLibrary(tester);
      await openRename(tester);
      await tester.enterText(find.byType(TextField).last, '   ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      // Typing clears the message.
      await tester.enterText(find.byType(TextField).last, 'A');
      await tester.pump();
      expect(find.text('Enter a name'), findsNothing);
    });

    testWidgets('Enter saves, as Save does', (tester) async {
      await pumpLibrary(tester);
      await openRename(tester);
      await tester.enterText(find.byType(TextField).last, 'By key');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await shows(tester, 'By key');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      final card = tester.widget<LibraryItemCard>(find.byType(LibraryItemCard));
      expect(card.item.title, 'By key');
    });

    testWidgets('up to 120 characters', (tester) async {
      await pumpLibrary(tester);
      await openRename(tester);
      await tester.enterText(find.byType(TextField).last, 'x' * 130);
      await tester.pump();
      expect(field(tester).controller!.text, 'x' * 120);
    });

    testWidgets('Cancel keeps the name', (tester) async {
      await pumpLibrary(tester);
      await openRename(tester);
      await tester.enterText(find.byType(TextField).last, 'Other');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      final card = tester.widget<LibraryItemCard>(find.byType(LibraryItemCard));
      expect(card.item.title, 'Q3 Product Spec');
    });

    testWidgets("a name that can't be saved: the message, the old name", (
      tester,
    ) async {
      await pumpLibrary(tester);
      await tester.runAsync(
        () => Directory('${tmp.path}/sample').delete(recursive: true),
      );
      await openRename(tester);
      await tester.enterText(find.byType(TextField).last, 'Lost');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await files(tester);
      await tester.pumpAndSettle();
      expect(find.text("Couldn't save the change."), findsOneWidget);
      final card = tester.widget<LibraryItemCard>(find.byType(LibraryItemCard));
      expect(card.item.title, 'Q3 Product Spec');
    });
  });
}
