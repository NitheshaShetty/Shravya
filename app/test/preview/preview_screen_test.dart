// The preview screen (ST-10 tasks D1 to D4).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_screen.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import 'maps.dart';
import 'listening_time_test.dart' show line;
import 'sample.dart';

void main() {
  late List<String> calls;
  late FixedController ctrl;
  late Directory tmp;

  setUp(() async {
    calls = [];
    tmp = await Directory.systemTemp.createTemp('preview_screen_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold scope.json.
    }
  });

  Future<void> pump(
    WidgetTester tester, {
    PreviewDocument? doc,
    ImportState? state,
    String at = '/home/preview',
    // Tall enough for the header and the "Start from" card (ST-11) plus
    // the start of the text.
    Size size = const Size(390, 1400),
  }) async {
    setPhone(tester, size: size);
    final start = state ?? sampleReady();
    ctrl = FixedController(start, calls);
    final d = doc ?? sampleDoc();
    await pumpApp(
      tester,
      overrides: [
        importControllerProvider.overrideWith(() => ctrl),
        if (start is ImportReady)
          keptDocumentProvider.overrideWithValue(KeptDocument(start)),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => d),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar))).go(at);
    await settle(tester);
  }

  Future<void> scrollBy(WidgetTester tester, double dy) async {
    await tester.drag(find.byType(SuperListView), Offset(0, -dy));
    await settle(tester);
  }

  group('D1 route and flow', () {
    testWidgets('Ready opens the preview in place of the import screen', (
      tester,
    ) async {
      await pump(
        tester,
        state: const ImportReading(sampleInfo),
        at: '/home/import',
      );
      expect(find.byType(ImportScreen), findsOneWidget);
      ctrl.set(sampleReady());
      await settle(tester);
      expect(find.byType(PreviewScreen), findsOneWidget);
      expect(find.byType(ImportScreen), findsNothing);
    });

    testWidgets('Back goes Home and keeps the document (ST-18)', (
      tester,
    ) async {
      await pump(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(PreviewScreen), findsNothing);
      final c = ProviderScope.containerOf(
        tester.element(find.byType(NavigationBar)),
      );
      expect(c.read(openDocumentProvider)?.id, sampleInfo.id);
      expect(find.text('CONTINUE LISTENING'), findsOneWidget);
    });

    testWidgets('the app bar back button does the same', (tester) async {
      await pump(tester);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.byType(PreviewScreen), findsNothing);
      expect(find.text('CONTINUE LISTENING'), findsOneWidget);
    });

    testWidgets('the document closing goes Home', (tester) async {
      await pump(tester);
      ProviderScope.containerOf(tester.element(find.byType(PreviewScreen)))
          .read(openDocumentProvider.notifier)
          .close();
      await settle(tester);
      expect(find.byType(PreviewScreen), findsNothing);
      expect(find.text('CONTINUE LISTENING'), findsNothing);
    });
  });

  group('D2 header and text', () {
    testWidgets('the header', (tester) async {
      await pump(tester);
      expect(find.text('Q3 Product Spec'), findsWidgets);
      expect(
        find.text(line('12 pages · 5 sections · approx. 3 h 10 min')),
        findsOneWidget,
      );
      expect(find.text('Starts at the beginning'), findsOneWidget);
      // ST-13: the listening bar under the text.
      expect(find.text('Play'), findsOneWidget);
      expect(find.textContaining('Page 2 has no text'), findsOneWidget);
      expect(find.text('Show skipped text'), findsOneWidget);
    });

    testWidgets('block kinds and pages', (tester) async {
      await pump(tester, size: const Size(390, 1600));
      final theme = Theme.of(tester.element(find.text('Overview')));
      TextStyle styleOf(String s) => tester.widget<Text>(find.text(s)).style!;
      expect(
        styleOf('Overview').fontSize,
        theme.textTheme.titleMedium!.fontSize,
      );
      expect(
        styleOf('Figure 1: the import flow').fontSize,
        theme.textTheme.bodyMedium!.fontSize,
      );
      expect(
        styleOf('Import | 2 s | 1 s').fontSize,
        theme.textTheme.bodyLarge!.fontSize,
      );
      expect(find.text('•  '), findsOneWidget);
      expect(find.text('Import | 2 s | 1 s'), findsOneWidget);
      expect(find.text('Page 1'), findsOneWidget);
      expect(find.text('Page 2'), findsOneWidget);
      expect(find.text('No text on this page'), findsOneWidget);
    });

    testWidgets('page labels by kind', (tester) async {
      await pump(tester, doc: sampleDoc(kind: PageKind.virtual));
      expect(find.text('Virtual page 1'), findsOneWidget);
    });

    test('page labels', () {
      final l = AppLocalizationsEn();
      expect(pageLabel(l, map(), 3), 'Page 3');
      expect(
        pageLabel(l, map(kind: PageKind.approximate), 3),
        'Page 3 (approx.)',
      );
      expect(pageLabel(l, map(kind: PageKind.virtual), 3), 'Virtual page 3');
      final printed = map(
        pages: 3,
        pageInfos: [
          for (final (n, label) in [(1, 'i'), (2, '2'), (3, '4')])
            PageInfo(n: n, label: label, hasText: true, blockCount: 1),
        ],
      );
      expect(pageLabel(l, printed, 1), 'Page 1 (printed i)');
      expect(pageLabel(l, printed, 2), 'Page 2');
      expect(pageLabel(l, printed, 3), 'Page 3 (printed 4)');
    });

    testWidgets('a placeholder while a chunk loads', (tester) async {
      final arrive = Completer<ChunkPages>();
      final doc = PreviewDocument(
        sampleDoc().map,
        ChunkCache((_) => arrive.future),
      );
      await pump(tester, doc: doc);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Loading page 1'), findsOneWidget);
      arrive.complete(byPage(sampleBlocks(12)));
      await settle(tester);
      expect(find.bySemanticsLabel('Loading page 1'), findsNothing);
      expect(find.text('Overview'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a broken chunk says so', (tester) async {
      final doc = PreviewDocument(
        sampleDoc().map,
        ChunkCache((_) async => throw const FormatException('bad')),
      );
      await pump(tester, doc: doc);
      expect(find.text("This part couldn't be shown"), findsWidgets);
    });

    testWidgets('a long block is drawn in pieces', (tester) async {
      final long = List.filled(1000, 'word').join(' '); // 4,999 characters.
      final m = map(
        pages: 1,
        kind: PageKind.virtual,
        pageInfos: const [
          PageInfo(n: 1, label: null, hasText: true, blockCount: 1),
        ],
      );
      final doc = PreviewDocument.memory(m, [
        TextChunk(
          schemaVersion: '1.1',
          documentId: m.documentId,
          chunk: 1,
          firstPage: 1,
          lastPage: 1,
          blocks: [block(1, 1, long)],
        ),
      ]);
      await pump(tester, doc: doc);
      final texts = tester
          .widgetList<Text>(find.textContaining('word word'))
          .map((t) => t.data!)
          .toList();
      expect(texts, hasLength(3));
      expect(texts.join(), long);
      expect(texts.every((t) => t.length <= pieceLength), isTrue);
    });

    test('pieces break at spaces', () {
      expect(pieces('short'), ['short']);
      expect(pieces('aaaa bbbb cccc', 10), ['aaaa bbbb ', 'cccc']);
      expect(pieces('a' * 25, 10), ['a' * 10, 'a' * 10, 'a' * 5]);
    });

    testWidgets('2,000 pages: only nearby pages are built', (tester) async {
      final doc = sampleDoc(pages: 2000);
      await pump(tester, doc: doc);
      final labels = find.textContaining(RegExp(r'^Page \d+$'));
      expect(labels.evaluate().length, lessThan(12));
      expect(doc.cache.kept, [1]);
      await scrollBy(tester, 3000);
      await scrollBy(tester, 3000);
      expect(labels.evaluate().length, lessThan(12));
      expect(doc.cache.kept.length, lessThanOrEqualTo(2));
    });
  });

  group('D3 show skipped text', () {
    testWidgets('skipped text is muted and labelled', (tester) async {
      await pump(tester, size: const Size(390, 1600));
      expect(find.text('Header'), findsWidgets);
      expect(find.text('Page number'), findsOneWidget);
      expect(find.text('Footer'), findsWidgets);
      final theme = Theme.of(tester.element(find.text('Overview')));
      final muted = tester.widget<Text>(find.text('1')).style!.color;
      expect(muted, isNot(theme.textTheme.bodyLarge!.color));
    });

    testWidgets('the switch hides them and keeps the paragraph in place', (
      tester,
    ) async {
      await pump(tester);
      // Scroll the switch up to the top of the screen.
      final listTop = tester.getTopLeft(find.byType(SuperListView)).dy;
      await scrollBy(
        tester,
        tester.getTopLeft(find.byType(SwitchListTile)).dy - listTop - 4,
      );
      double y(String s) => tester.getTopLeft(find.text(s)).dy;
      final before = y('Overview');

      await tester.tap(find.byType(Switch));
      await settle(tester);
      expect(find.text('Page number'), findsNothing);
      expect(find.text('Header'), findsNothing);
      expect(y('Overview'), moreOrLessEquals(before, epsilon: 1));

      await tester.tap(find.byType(Switch));
      await settle(tester);
      expect(find.text('Page number'), findsOneWidget);
      expect(y('Overview'), moreOrLessEquals(before, epsilon: 1));
    });

    testWidgets('deep in the text, the top paragraph stays at the top', (
      tester,
    ) async {
      final doc = sampleDoc(pages: 60);
      await pump(tester, doc: doc);
      // Turn skipped text off far down, through the controller (the switch
      // has scrolled away).
      await scrollBy(tester, 6000);
      final listTop = tester.getTopLeft(find.byType(SuperListView)).dy;
      final candidates = find.textContaining('Paragraph ');
      final tops = {
        for (final e in candidates.evaluate())
          (e.widget as Text).data!: tester
              .getTopLeft(find.byWidget(e.widget))
              .dy,
      }..removeWhere((_, v) => v < listTop);
      final first = tops.entries.reduce((a, b) => a.value < b.value ? a : b);
      ProviderScope.containerOf(tester.element(find.byType(PreviewScreen)))
          .read(previewControllerProvider.notifier)
          .showSkipped(false);
      await settle(tester);
      expect(
        tester.getTopLeft(find.text(first.key)).dy,
        moreOrLessEquals(first.value, epsilon: 1),
      );
    });
  });

  group('D4 start listening from here', () {
    testWidgets('tap, choose: marker, header line and scope.json', (
      tester,
    ) async {
      await pump(tester);
      const para = 'This spec covers the plan for the third quarter.';
      await tester.tap(find.text(para));
      await settle(tester);
      expect(find.text('Start listening from here'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text(para), findsNWidgets(2)); // Text and sheet.
      await tester.tap(find.text('Start listening from here'));
      await settle(tester);
      expect(find.text('Starts here'), findsOneWidget);
      expect(find.text('Starts at page 1'), findsOneWidget);
      // The write runs in the test's fake time: let real time pass too.
      final f = File('${tmp.path}/sample/scope.json');
      for (
        var i = 0;
        i < 50 && (f.existsSync() ? f.lengthSync() : 0) == 0;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      final json = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      expect(validateStructure(ContractKind.scope, json), isEmpty);
      expect(json, {
        'schemaVersion': '1.0',
        'kind': 'startFrom',
        'target': {'type': 'block', 'block': 'p1-b3'},
      });
    });

    testWidgets('Cancel changes nothing', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Overview'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(find.text('Starts here'), findsNothing);
      expect(find.text('Starts at the beginning'), findsOneWidget);
    });

    testWidgets('a skipped block opens no sheet', (tester) async {
      await pump(tester, size: const Size(390, 1600));
      await tester.tap(find.text('1'));
      await settle(tester);
      expect(find.text('Start listening from here'), findsNothing);
    });

    testWidgets('a second choice replaces the first', (tester) async {
      // Tall enough to show page 3 under the header (ST-12's voice row).
      await pump(tester, size: const Size(390, 1700));
      Future<void> choose(String s) async {
        await tester.tap(find.text(s));
        await settle(tester);
        await tester.tap(find.text('Start listening from here'));
        await settle(tester);
      }

      await choose('Overview');
      await choose(filler(32));
      expect(find.text('Starts here'), findsOneWidget);
      expect(find.text('Starts at page 3'), findsOneWidget);
    });

    testWidgets('the sheet shows the first 120 characters', (tester) async {
      await pump(tester, size: const Size(390, 1600));
      await tester.tap(find.text(filler(32)));
      await settle(tester);
      final excerpt = '${filler(32).substring(0, 120).trimRight()}…';
      expect(find.text(excerpt), findsOneWidget);
      expect(find.text('Page 3'), findsWidgets);
    });
  });
}
