// Touch targets, labels, contrast and large text on the preview and its
// sheet, in both themes (ST-10 task E1, as ST-08 G1-G2).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/import/import_controller.dart';
import 'package:shravya/src/preview/preview_controller.dart';
import 'package:shravya/src/preview/preview_screen.dart';
import 'package:shravya/src/preview/start_point.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../helpers.dart';
import '../import/fakes.dart';
import 'sample.dart';

const _para = 'This spec covers the plan for the third quarter.';

void main() {
  Future<void> open(WidgetTester tester, ThemeChoice choice) async {
    final doc = sampleDoc();
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      overrides: [
        importControllerProvider.overrideWith(
          () => FixedController(sampleReady(), []),
        ),
        previewDocumentProvider.overrideWith((ref) => doc),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .go('/home/preview');
    await settle(tester);
    // A start point, so the marker is checked too.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PreviewScreen)),
    );
    container.read(previewControllerProvider.notifier).state = PreviewSettings(
      scope: scopeAt(block(3, 2, filler(32))),
      resolved: resolvedAt(doc.map, block(3, 2, filler(32))),
    );
    await settle(tester);
  }

  Future<void> guidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('E1 guidelines: preview, ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester, size: const Size(390, 1800));
      await open(tester, choice);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 guidelines: sheet, ${choice.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      // Tall enough to show the paragraph under the "Start from" card.
      setPhone(tester, size: const Size(390, 1400));
      await open(tester, choice);
      await tester.tap(find.text(_para));
      await settle(tester);
      await guidelines(tester);
      semantics.dispose();
    });

    testWidgets('E1 text at 200% on 360 x 640: ${choice.name}', (tester) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await open(tester, choice);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text(_para),
        200,
        scrollable: find
            .descendant(
              of: find.byType(SuperListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle(tester); // A tap while the list still moves only stops it.
      await tester.tap(find.text(_para));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Start listening from here').hitTestable(), findsOne);
    });
  }

  testWidgets('E1 each paragraph is one item with the hint', (tester) async {
    final semantics = tester.ensureSemantics();
    setPhone(tester, size: const Size(390, 1800));
    await open(tester, ThemeChoice.light);
    // TalkBack says "Double-tap to choose where listening starts".
    expect(
      tester.getSemantics(find.text(_para)),
      isSemantics(
        label: _para,
        hasTapAction: true,
        onTapHint: 'choose where listening starts',
      ),
    );
    expect(
      tester.getSemantics(find.text(filler(32))),
      isSemantics(label: 'Starts here\n${filler(32)}', hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Q3 Product Spec').last),
      isSemantics(
        label: 'Header, skipped\nQ3 Product Spec',
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });
}
