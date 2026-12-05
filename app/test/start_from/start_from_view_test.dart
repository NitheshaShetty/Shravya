// The "Start from" card and the full section list (ST-11 tasks D1, D2).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/start_from/section_list_screen.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/maps.dart';
import '../preview/sample.dart';

/// The sample text with [n] made-up sections (levels 1 to 3 in turn).
PreviewDocument manySections(int n) {
  final base = sampleDoc();
  final m = base.map;
  final sections = [
    for (var i = 1; i <= n; i++)
      Section(
        id: 'm$i',
        title: 'Part $i',
        level: (i - 1) % 3 + 1,
        parent: null,
        startBlock: 'p${(i - 1) % 10 + 3}-b2',
        startPage: (i - 1) % 10 + 3,
      ),
  ];
  return PreviewDocument(
    map(
      pages: m.totals.pages,
      sections: n,
      sectionList: sections,
      pageInfos: m.pages,
    ),
    base.cache,
  );
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('start_from_view_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold scope.json.
    }
  });

  Future<void> pump(WidgetTester tester, [PreviewDocument? doc]) async {
    setPhone(tester, size: const Size(390, 1400));
    final d = doc ?? sampleDoc();
    await pumpApp(
      tester,
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => d),
        cardPauseProvider.overrideWithValue(Duration.zero),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await settle(tester);
  }

  Finder field(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(TextField));
  FilledButton button(WidgetTester tester) => tester.widget<FilledButton>(
    find.descendant(
      of: find.byType(StartFromView),
      matching: find.byType(FilledButton),
    ),
  );
  String buttonText(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(
          of: find.descendant(
            of: find.byType(StartFromView),
            matching: find.byType(FilledButton),
          ),
          matching: find.byType(Text),
        ),
      )
      .data!;
  Future<void> typeStart(WidgetTester tester, String t) async {
    await tester.enterText(field('Start at page'), t);
    await settle(tester);
  }

  group('D1 the card', () {
    testWidgets('Section tab: the list with pages, the button', (tester) async {
      await pump(tester);
      expect(find.text('Start from'), findsOneWidget);
      expect(find.text('Section'), findsOneWidget);
      expect(find.text('Page'), findsOneWidget);
      for (final (title, page) in [
        ('1. Overview', 1),
        ('2. Market', 3),
        ('3. Pricing', 6),
        ('4. Roadmap', 9),
        ('5. Appendix', 11),
      ]) {
        expect(find.text(title), findsOneWidget);
        expect(find.text('p. $page'), findsOneWidget);
      }
      expect(find.textContaining('All sections'), findsNothing); // Only 5.
      expect(buttonText(tester), 'Start from Overview');
      expect(button(tester).onPressed, isNotNull);

      await tester.tap(find.text('3. Pricing'));
      await settle(tester);
      expect(buttonText(tester), 'Start from Pricing');
      await tester.tap(find.text('Play only this section, then stop'));
      await settle(tester);
      expect(buttonText(tester), 'Play Pricing only');
    });

    testWidgets('Page tab: range, hint, button; a range', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Page'));
      await settle(tester);
      expect(find.text('Page 1 to 12'), findsOneWidget);
      expect(buttonText(tester), 'Enter a valid page');
      expect(button(tester).onPressed, isNull);
      expect(find.textContaining('Enter a page from'), findsNothing);

      await typeStart(tester, '7');
      expect(find.text('In 3. Pricing · PDF page 7'), findsOneWidget);
      expect(buttonText(tester), 'Start from page 7');
      expect(button(tester).onPressed, isNotNull);

      await tester.tap(find.text('Stop at page'));
      await settle(tester);
      expect(tester.widget<TextField>(field('End page')).controller!.text, '8');
      expect(buttonText(tester), 'Play pages 7 to 8');
    });

    testWidgets('bad pages: messages and a disabled button', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Page'));
      await settle(tester);
      for (final t in ['0', '13', 'x', '4.5']) {
        await typeStart(tester, t);
        expect(find.text('Enter a page from 1 to 12'), findsOneWidget);
        expect(buttonText(tester), 'Enter a valid page');
        expect(button(tester).onPressed, isNull);
      }
      await typeStart(tester, '7');
      await tester.tap(find.text('Stop at page'));
      await settle(tester);
      await tester.enterText(field('End page'), '3');
      await settle(tester);
      expect(find.text('Enter an end page from 7 to 12'), findsOneWidget);
      expect(button(tester).onPressed, isNull);
    });

    testWidgets('a page with no text says where it starts', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Page'));
      await settle(tester);
      await typeStart(tester, '2');
      expect(
        find.text('Page 2 has no text to read. Starts at page 3.'),
        findsOneWidget,
      );
    });

    testWidgets('no sections: the Page tab only, with the note', (
      tester,
    ) async {
      await pump(tester, sampleDoc(sections: false));
      expect(find.text('Section'), findsNothing);
      expect(
        find.text(
          'No sections were found in this document. Choose a page instead.',
        ),
        findsOneWidget,
      );
      expect(find.text('Start at page'), findsOneWidget);
      await typeStart(tester, '5');
      expect(find.text('PDF page 5'), findsOneWidget); // No section to name.
    });

    testWidgets('page kinds: approximate and virtual ranges', (tester) async {
      await pump(tester, sampleDoc(kind: PageKind.approximate));
      await tester.tap(find.text('Page'));
      await settle(tester);
      expect(find.text('Page 1 to 12 (approx.)'), findsOneWidget);
      await typeStart(tester, '4');
      expect(find.text('In 2. Market · Page 4 (approx.)'), findsOneWidget);
    });

    testWidgets('virtual pages', (tester) async {
      await pump(tester, sampleDoc(kind: PageKind.virtual, sections: false));
      expect(find.text('Virtual page 1 to 12'), findsOneWidget);
      await typeStart(tester, '4');
      expect(find.text('Virtual page 4'), findsWidgets);
    });

    test('printed labels in the hint, short titles', () {
      final l = AppLocalizationsEn();
      final m = map(
        pages: 3,
        pageInfos: [
          for (final (n, label) in [(1, 'i'), (2, '2'), (3, '1')])
            PageInfo(n: n, label: label, hasText: true, blockCount: 1),
        ],
      );
      expect(hintPage(l, m, 1), 'PDF page 1 (printed i)');
      expect(hintPage(l, m, 2), 'PDF page 2');
      expect(hintPage(l, m, 3), 'PDF page 3 (printed 1)');
      expect(shortTitle('3. Pricing'), 'Pricing');
      expect(shortTitle('2.1 Tiers'), 'Tiers');
      expect(shortTitle('Pricing'), 'Pricing');
      expect(shortTitle('2026'), '2026');
    });
  });

  group('D2 all sections', () {
    testWidgets('the full list: choose one far down and come back', (
      tester,
    ) async {
      await pump(tester, manySections(899));
      expect(find.text('All sections (899)'), findsOneWidget);
      expect(find.text('Part 1'), findsOneWidget);
      expect(find.text('Part 6'), findsNothing); // Five in the card.
      await tester.tap(find.text('All sections (899)'));
      await settle(tester);
      expect(find.byType(SectionListScreen), findsOneWidget);
      expect(find.text('All sections'), findsOneWidget);
      // Far down the list: jump near it, then bring it fully on screen.
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(SectionListScreen),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(636 * 48.0);
      await settle(tester);
      await tester.ensureVisible(find.text('Part 640'));
      await settle(tester);
      await tester.tap(find.text('Part 640'));
      await settle(tester);
      expect(find.byType(SectionListScreen), findsNothing);
      // The card's short list now starts at the chosen section.
      expect(find.text('Part 640'), findsOneWidget);
      expect(find.text('Part 644'), findsOneWidget);
      expect(buttonText(tester), 'Start from Part 640');
    });

    testWidgets('sub-sections are indented; the chosen row is marked', (
      tester,
    ) async {
      await pump(tester, manySections(6));
      double left(String t) => tester.getTopLeft(find.text(t)).dx;
      expect(left('Part 2'), greaterThan(left('Part 1')));
      expect(left('Part 3'), greaterThan(left('Part 2')));
      expect(left('Part 4'), left('Part 1'));
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Part 1')),
        isSemantics(label: 'Part 1, page 3', isSelected: true, isButton: true),
      );
      semantics.dispose();
    });

    testWidgets('Back from the list keeps the card as it was', (tester) async {
      await pump(tester, manySections(20));
      await tester.tap(find.text('Part 3'));
      await settle(tester);
      await tester.tap(find.text('All sections (20)'));
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      expect(buttonText(tester), 'Start from Part 3');
    });
  });

  group('D3 choosing', () {
    Future<void> choose(WidgetTester tester) async {
      await tester.tap(
        find.descendant(
          of: find.byType(StartFromView),
          matching: find.byType(FilledButton),
        ),
      );
      await settle(tester);
    }

    ProviderContainer container(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(PreviewScreen)));

    double topOf(WidgetTester tester, String text) =>
        tester.getTopLeft(find.text(text)).dy;

    testWidgets('section only: markers, the line, and the jump', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('3. Pricing'));
      await settle(tester);
      await tester.tap(find.text('Play only this section, then stop'));
      await settle(tester);
      await choose(tester);
      // Jumped: the start is near the top of the list, under the app bar.
      expect(find.text(filler(62)), findsOneWidget);
      expect(topOf(tester, filler(62)), lessThan(200));
      expect(find.text('Starts here'), findsOneWidget);
      expect(find.text('Ends here'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Ends here')).dy,
        greaterThan(topOf(tester, filler(84))),
      );
      final settings = container(tester).read(previewControllerProvider);
      expect(settings.resolved!.endBlock, 'p8-b4');
    });

    testWidgets('deep in a 60-page document the start comes on screen', (
      tester,
    ) async {
      await pump(tester, sampleDoc(pages: 60, sections: false));
      await typeStart(tester, '50');
      await choose(tester);
      expect(find.text(filler(502)), findsOneWidget);
      expect(topOf(tester, filler(502)), inInclusiveRange(0, 300));
      expect(find.text('Starts here'), findsOneWidget);
    });

    testWidgets('Start from the beginning removes the choice', (tester) async {
      await pump(tester);
      await choose(tester); // Start from Overview.
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Start from the beginning'),
        -300,
        scrollable: list,
      );
      await settle(tester);
      expect(find.text('Starts at 1. Overview (page 1)'), findsOneWidget);
      await tester.tap(find.text('Start from the beginning'));
      await settle(tester);
      expect(find.text('Starts at the beginning'), findsOneWidget);
      expect(find.text('Start from the beginning'), findsNothing);
      expect(find.text('Starts here'), findsNothing);
      expect(
        container(tester).read(previewControllerProvider).scope,
        isA<WholeScope>(),
      );
    });

    test('the scope line for each kind', () {
      final l = AppLocalizationsEn();
      final m = sampleDoc().map;
      ResolvedScope r(int page, [String? end]) => ResolvedScope(
        start: Position(
          documentId: 'd',
          fingerprint: 'f',
          block: 'p$page-b2',
          offset: 0,
          page: page,
          section: null,
          updatedAt: '2026-12-04T00:00:00Z',
        ),
        endBlock: end,
        skippedPages: const [],
        containingSection: null,
      );
      String line(Scope s, ResolvedScope? res) =>
          scopeLine(l, m, PreviewSettings(scope: s, resolved: res));
      expect(line(const WholeScope(), null), 'Starts at the beginning');
      expect(
        line(const StartFromScope(PageTarget(7)), r(7)),
        'Starts at page 7',
      );
      expect(
        line(const StartFromScope(PageTarget(2)), r(3)),
        'Starts at page 3', // Page 2 has no text.
      );
      expect(
        line(const StartFromScope(BlockTarget('p7-b3')), r(7)),
        'Starts at page 7',
      );
      expect(
        line(const StartFromScope(SectionTarget('s3')), r(6)),
        'Starts at 3. Pricing (page 6)',
      );
      expect(
        line(const SectionOnlyScope('s3'), r(6, 'p8-b4')),
        'Plays 3. Pricing only (pages 6 to 8)',
      );
      expect(
        line(const SectionOnlyScope('s3'), r(6, 'p6-b4')),
        'Plays 3. Pricing only (page 6)',
      );
      expect(line(const PageRangeScope(10, 25), r(10)), 'Plays pages 10 to 25');
      expect(line(const PageRangeScope(7, 7), r(7)), 'Plays page 7 only');
    });

    testWidgets('a tapped paragraph replaces the card choice, no jump', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('5. Appendix'));
      await settle(tester);
      await choose(tester);
      final c = container(tester);
      expect(c.read(previewControllerProvider).start!.block, 'p11-b2');
      final jumps = c.read(previewControllerProvider).jumps;
      await tester.tap(find.text(filler(113)));
      await settle(tester);
      await tester.tap(find.text('Start listening from here'));
      await settle(tester);
      expect(c.read(previewControllerProvider).start!.block, 'p11-b3');
      expect(c.read(previewControllerProvider).jumps, jumps);
      expect(find.text('Starts here'), findsOneWidget);
    });
  });
}
