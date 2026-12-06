// ST-18 D3: "Resume from…" (spec 4.5.1, plan 3.6): the sheet's "Last
// position" row in each state, and each choice opening the player where it
// should, with Return offered after a section or a page.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/app.dart';
import 'package:shravya/src/go_to/go_to.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/library/resume_from_sheet.dart';
import 'package:shravya/src/player/player_screen.dart';
import 'package:shravya/src/reading/reading_controller.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/voices/voice_engine.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../home/continue_card_test.dart' show aditi, keptSample, placeOn;
import '../preview/sample.dart';
import '../voices/fake_engine.dart';

final otherReady = ImportReady(
  const ImportInfo(
    name: 'Notes.pdf',
    sizeBytes: 10,
    type: DocType.pdf,
    id: 'other',
  ),
  12,
  5,
  null,
  100,
);

ItemInfo infoOf(String title) => ItemInfo(
  added: DateTime(2026, 12, 1),
  pages: 12,
  pageKind: PageKind.pdf,
  mapTitle: title,
);

void main() {
  group('the "Last position" row', () {
    final l = AppLocalizationsEn();
    final map = sampleDoc().map;
    LibraryItem item({SavedPlace? place, Scope scope = const WholeScope()}) =>
        LibraryItem(
          ready: sampleReady(),
          info: infoOf('Q3'),
          place: place,
          scope: scope,
        );

    test('the saved place: section and page', () {
      expect(
        lastPositionLine(l, item(place: placeOn(9)), map),
        'Last position: 4. Roadmap, page 9',
      );
    });
    test('no sections: the page', () {
      expect(
        lastPositionLine(l, item(place: placeOn(9, sections: false)), map),
        'Last position: page 9',
      );
    });
    test('never played: the start, or the choice\'s first page', () {
      expect(lastPositionLine(l, item(), map), 'Start: page 1');
      expect(
        lastPositionLine(l, item(scope: const PageRangeScope(4, 6)), map),
        'Start: page 4',
      );
      expect(
        lastPositionLine(l, item(scope: const SectionOnlyScope('s3')), map),
        'Start: page 6',
      );
    });
    test('finished: from the start', () {
      expect(
        lastPositionLine(l, item(place: placeOn(12, finished: true)), map),
        'From the start',
      );
    });
  });

  group('the sheet', () {
    late Directory tmp;
    late ImportStore store;
    late FakeEngine engine;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('resumefrom_');
      store = ImportStore(tmp);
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

    Future<void> frames(WidgetTester tester, [int n = 12]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    /// The sample (open, saved on page 9) and "other", with a real map.
    Future<void> pumpLibrary(
      WidgetTester tester, {
      String otherMap = '',
    }) async {
      final items = (await tester.runAsync(() async {
        Future<LibraryItem> folder(
          ImportReady ready,
          String title,
          String map, [
          SavedPlace? place,
        ]) async {
          final f = await store.create(ready.info.id!);
          await f.manifest.writeAsString(map);
          await f.writeReady(ready);
          await f.writeItem(infoOf(title));
          if (place != null) await f.writePlace(place);
          return LibraryItem(ready: ready, info: infoOf(title), place: place);
        }

        final json = jsonEncode(sampleDoc().map.toJson());
        return [
          await folder(sampleReady(), 'Q3 Product Spec', json, placeOn(9)),
          await folder(otherReady, 'Notes', otherMap.isEmpty ? json : otherMap),
        ];
      }))!;
      engine = FakeEngine([aditi]);
      setPhone(tester, size: const Size(390, 1400));
      await pumpApp(
        tester,
        engine: engine,
        overrides: [
          ...keptSample(tmp, place: placeOn(9)),
          startLibraryProvider.overrideWithValue(items),
          libraryFactsProvider.overrideWith(
            (ref, id) async => const LibraryFacts(),
          ),
        ],
      );
      await files(tester);
      await tester.pumpAndSettle();
      await tapTab(tester, 'Library');
    }

    Future<void> openSheet(WidgetTester tester, String title) async {
      await tester.tap(find.byTooltip('More options for $title'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resume from…'));
      await tester.pump();
      await files(tester);
      await tester.pumpAndSettle();
    }

    /// After a choice: the item opens, reading starts, the player shows.
    Future<void> started(WidgetTester tester) async {
      // Opening another item reads its files.
      for (var i = 0; i < 3; i++) {
        await frames(tester);
        await files(tester);
      }
      engine.say(const SpeechStarted());
      await frames(tester, 6);
    }

    ProviderContainer container(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(ShravyaApp)));

    testWidgets('the title, the last position, the tabs', (tester) async {
      await pumpLibrary(tester);
      await openSheet(tester, 'Q3 Product Spec');
      expect(find.text('Resume from'), findsOneWidget);
      expect(find.text('Last position: 4. Roadmap, page 9'), findsOneWidget);
      expect(find.text('Section'), findsOneWidget);
      expect(find.text('Page'), findsOneWidget);
      // Closing it changes nothing.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(
        container(tester).read(readingProvider).status,
        ReadingStatus.idle,
      );
    });

    testWidgets('the last position: the player, reading from the place', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await openSheet(tester, 'Q3 Product Spec');
      await tester.tap(find.text('Last position: 4. Roadmap, page 9'));
      await started(tester);
      final c = container(tester);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(c.read(readingProvider).status, ReadingStatus.playing);
      expect(c.read(readingProvider).position!.block, 'p9-b2');
      expect(c.read(goToProvider).open, isFalse);
    });

    testWidgets('a section: read there, Return offered, place kept', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await openSheet(tester, 'Q3 Product Spec');
      await tester.tap(find.text('3. Pricing'));
      await started(tester);
      final c = container(tester);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(c.read(readingProvider).position!.block, 'p6-b2');
      expect(c.read(goToProvider).from!.block, 'p9-b2');
      expect(c.read(resumePositionProvider)!.block, 'p9-b2');
      expect(find.textContaining('Jumped from'), findsOneWidget);
    });

    testWidgets('a page of another item: it opens and reads there', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await openSheet(tester, 'Notes');
      expect(find.text('Start: page 1'), findsOneWidget);
      await tester.tap(find.text('Page'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '7');
      await tester.pump();
      await tester.tap(find.text('Go to page 7'));
      await started(tester);
      final c = container(tester);
      expect(c.read(openDocumentProvider)?.id, 'other');
      expect(c.read(readingProvider).position!.page, 7);
      // Never played: nothing to return to.
      expect(c.read(goToProvider).open, isFalse);
      expect(find.byType(PlayerScreen), findsOneWidget);
    });

    testWidgets("a map that can't be read: can't be opened", (tester) async {
      await pumpLibrary(tester, otherMap: '{');
      await openSheet(tester, 'Notes');
      expect(
        find.text("This document can't be opened. Delete it?"),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(container(tester).read(openDocumentProvider)?.id, sampleInfo.id);
    });

    testWidgets('Back from the player: the Library again', (tester) async {
      await pumpLibrary(tester);
      await openSheet(tester, 'Q3 Product Spec');
      await tester.tap(find.text('Last position: 4. Roadmap, page 9'));
      await started(tester);
      unawaited(container(tester).read(readingProvider.notifier).pause());
      await frames(tester);
      await tester.tap(find.byTooltip('Minimise player'));
      await frames(tester);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerScreen), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
    });
  });
}
