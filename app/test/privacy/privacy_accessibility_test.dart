// Settings' Privacy section and the policy screen: touch targets, labels,
// contrast and 200% text, both themes (ST-25 task B5, as ST-08 G1-G2).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/privacy/policy_screen.dart';
import 'package:shravya/src/theme/theme_choice.dart';
import 'package:shravya/src/theme/tokens.dart';

import '../helpers.dart';
import 'sample_policy.dart';

void main() {
  Future<void> open(WidgetTester tester, ThemeChoice choice, String at) async {
    // The fixed sample policy: these checks are about layout, not words.
    await pumpApp(
      tester,
      store: MemoryThemeChoiceStore(choice),
      overrides: [policyMarkdownProvider.overrideWith((ref) async => sample)],
    );
    if (at == '/settings') {
      await tapTab(tester, 'Settings');
    } else {
      GoRouterHelper(tester.element(find.byType(NavigationBar))).push(at);
      await tester.pumpAndSettle();
    }
  }

  Finder policyList() => find
      .descendant(
        of: find.byType(PolicyScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final at in ['/settings', '/settings/privacy']) {
      testWidgets('B5 guidelines: $at, ${choice.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        setPhone(tester, size: const Size(390, 1200));
        await open(tester, choice, at);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        if (at == '/settings') {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } else {
          // Flutter's check misreads this screen's small lines (1.91 for a
          // 6.3:1 pair), as in ST-14 and ST-20. Instead: every text colour
          // here is one theme_test checks at 4.5:1 on the background.
          final c = Theme.of(tester.element(find.byType(PolicyScreen)))
              .extension<ShravyaColors>()!;
          final colors = <Color?>{
            for (final w in tester.widgetList<RichText>(
              find.descendant(
                of: find.byType(PolicyScreen),
                matching: find.byType(RichText),
              ),
            ))
              (w.text as TextSpan).style?.color,
            for (final w in tester.widgetList<EditableText>(
              find.descendant(
                of: find.byType(PolicyScreen),
                matching: find.byType(EditableText),
              ),
            ))
              w.style.color,
          };
          expect(
            colors.difference({c.text, c.textSecondary, c.accentText}),
            isEmpty,
          );
        }
        semantics.dispose();
      });
    }

    testWidgets('B5 Settings at 200%: the row is reachable, ${choice.name}', (
      tester,
    ) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await open(tester, choice, '/settings');
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Privacy policy'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Privacy policy').hitTestable(), findsOneWidget);
    });

    testWidgets('B5 the policy at 200%: wraps, the end is reachable, '
        '${choice.name}', (tester) async {
      setPhone(tester, size: const Size(360, 640), textScale: 2);
      await open(tester, choice, '/settings/privacy');
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text(privacyPolicyUrl),
        300,
        scrollable: policyList(),
      );
      expect(tester.takeException(), isNull);
      expect(find.text(privacyPolicyUrl).hitTestable(), findsOneWidget);
    });
  }
}
