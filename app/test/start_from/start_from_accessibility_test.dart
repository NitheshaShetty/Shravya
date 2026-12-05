// Touch targets, labels, contrast and large text on the "Start from" card,
// the full section list and the scope line, in both themes (ST-11 task E1).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/import/import_store.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_document.dart';
import 'package:shravya/src/start_from/start_from_card.dart';
import 'package:shravya/src/start_from/start_from_view.dart';
import 'package:shravya/src/theme/theme_choice.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import '../preview/sample.dart';
import 'start_from_view_test.dart' show manySections;

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('start_from_a11y_');
    await Directory('${tmp.path}/sample').create();
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows: a write started in fake time may still hold scope.json.
    }
  });

  Future<void> open(
    WidgetTester tester,
    ThemeChoice choice, {
    PreviewDocument? doc,
  }) async {
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        importStoreProvider.overrideWithValue(ImportStore(tmp)),
        previewDocumentProvider.overrideWith((ref) => doc ?? sampleDoc()),
        cardPauseProvider.overrideWithValue(Duration.zero),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await settle(tester);
  }

  Future<void> guidelines(WidgetTester tester) async {
    // A focused field's coloured outline is not text: check without focus.
    FocusManager.instance.primaryFocus?.unfocus();
    // Colours fade when the button or a field changes state: let them end.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await withUncutPreviewText(tester, () async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }

  Finder startField() => find.ancestor(
    of: find.text('Start at page'),
    matching: find.byType(TextField),
  );

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('E1 Section tab with "All sections": ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester, size: const Size(390, 1400));
      await open(tester, choice, doc: manySections(12));
      await tester.tap(find.text('Play only this section, then stop'));
      await settle(tester);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 Page tab with a range and a message: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester, size: const Size(390, 1400));
      await open(tester, choice);
      await tester.tap(find.text('Page'));
      await settle(tester);
      await tester.enterText(startField(), '2');
      await settle(tester);
      expect(
        find.text('Page 2 has no text to read. Starts at page 3.'),
        findsOneWidget,
      );
      await guidelines(tester);
      // A range with nothing to read (page 2 only), then a bad page: the
      // messages and the disabled button must be readable too.
      await tester.tap(find.text('Stop at page'));
      await settle(tester);
      expect(find.text('Nothing to read in this part.'), findsOneWidget);
      await guidelines(tester);
      await tester.enterText(startField(), '99');
      await settle(tester);
      expect(find.text('Enter a page from 1 to 12'), findsOneWidget);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 the full list and the scope line: ${choice.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester, size: const Size(390, 1400));
      await open(tester, choice, doc: manySections(30));
      await tester.tap(find.text('All sections (30)'));
      await settle(tester);
      await guidelines(tester);
      await tester.tap(find.text('Part 4'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(StartFromView),
          matching: find.byType(FilledButton),
        ),
      );
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('Start from the beginning'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      expect(find.textContaining('Starts at Part 4'), findsOneWidget);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 text at 200% on 360 x 640: ${choice.name}', (tester) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await open(tester, choice, doc: manySections(12));
      expect(tester.takeException(), isNull);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('All sections (12)'),
        200,
        scrollable: list,
      );
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('Page'),
        -200,
        scrollable: list,
      );
      await settle(tester);
      await tester.tap(find.text('Page'));
      await settle(tester);
      await tester.scrollUntilVisible(startField(), 200, scrollable: list);
      await settle(tester);
      await tester.enterText(startField(), '99');
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Enter a page from 1 to 12'),
        200,
        scrollable: list,
      );
      expect(find.text('Enter a page from 1 to 12'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Enter a valid page'),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('E1 screen reader: tabs, rows and the button', (tester) async {
    final semantics = tester.ensureSemantics();
    setPhone(tester, size: const Size(390, 1400));
    await open(tester, ThemeChoice.light);
    expect(
      tester.getSemantics(find.text('Section')),
      isSemantics(label: 'Section', isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('3. Pricing')),
      isSemantics(label: '3. Pricing, page 6', isButton: true),
    );
    expect(
      tester.getSemantics(find.text('Start from Overview')),
      isSemantics(label: 'Start from Overview', isButton: true),
    );
    semantics.dispose();
  });
}
