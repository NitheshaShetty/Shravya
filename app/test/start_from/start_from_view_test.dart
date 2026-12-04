// The "Start from" card and the full section list (ST-11 tasks D1, D2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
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
          of: find.byType(FilledButton),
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
      expect(
        tester.widget<TextField>(field('Stop at page').last).controller!.text,
        '8',
      );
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
      await tester.enterText(field('Stop at page').last, '3');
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
}
