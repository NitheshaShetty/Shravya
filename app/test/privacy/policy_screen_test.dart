// Settings' Privacy section and the policy screen (ST-25 spec 4.1, 4.2,
// task A3).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/privacy/policy_screen.dart';

import '../helpers.dart';

const sample = '''<!-- a note for the author -->
# Shravya privacy policy

- **Effective:** 1 January 2027
- **Contact:** privacy@example.com

Shravya reads aloud.

## The short version

- **Your documents stay on your phone.** It sends
  nothing.

### Smaller

Last words.
''';

String path(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri.path;

void main() {
  Future<void> openSettings(WidgetTester tester, {String md = sample}) async {
    setPhone(tester, size: const Size(390, 1200));
    await pumpApp(
      tester,
      overrides: [policyMarkdownProvider.overrideWith((ref) async => md)],
    );
    await tapTab(tester, 'Settings');
  }

  testWidgets('Settings: the Privacy section, the line and the row', (
    tester,
  ) async {
    await openSettings(tester);
    expect(find.text('PRIVACY'), findsOneWidget);
    expect(
      find.text(
        'Your documents stay on this phone. Shravya has no account and '
        'sends nothing.',
      ),
      findsOneWidget,
    );
    final row = find.widgetWithText(ListTile, 'Privacy policy');
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    // Above the version line.
    expect(
      tester.getTopLeft(row).dy,
      lessThan(tester.getTopLeft(find.textContaining('Version')).dy),
    );
  });

  testWidgets('the row reads as one button to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await openSettings(tester);
    expect(
      find.bySemanticsLabel('Privacy policy, opens the policy'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the row opens the policy above the tabs; Back returns', (
    tester,
  ) async {
    await openSettings(tester);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.byType(PolicyScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PolicyScreen), findsNothing);
    expect(find.text('PRIVACY'), findsOneWidget);
  });

  testWidgets('the policy: headings, bullets, bold; no notes; the end', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openSettings(tester);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    // The title is in the app bar, not repeated.
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Shravya privacy policy'), findsNothing);
    expect(find.textContaining('a note for the author'), findsNothing);
    expect(find.text('Shravya reads aloud.'), findsOneWidget);
    expect(
      find.text(
        'Your documents stay on your phone. It sends nothing.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    for (final h in ['The short version', 'Smaller']) {
      final node = tester.getSemantics(find.text(h, findRichText: true));
      expect(node.flagsCollection.isHeader, isTrue, reason: h);
    }
    // Bold: the first words of the bullet.
    final rich = tester.widget<RichText>(
      find.text(
        'Your documents stay on your phone. It sends nothing.',
        findRichText: true,
      ),
    );
    final bold = (rich.text as TextSpan).children!.first as TextSpan;
    final inner = bold.children!.first as TextSpan;
    expect(inner.text, 'Your documents stay on your phone.');
    expect(inner.style!.fontWeight, FontWeight.w700);
    await tester.scrollUntilVisible(
      find.text(privacyPolicyUrl),
      200,
      // The list's own; the selectable link has one too.
      scrollable: find
          .descendant(
            of: find.byType(PolicyScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Effective 1 January 2027'), findsOneWidget);
    expect(find.text('Also at:'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the real bundled policy opens', (tester) async {
    setPhone(tester, size: const Size(390, 1200));
    await pumpApp(tester);
    await tapTab(tester, 'Settings');
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('The short version', findRichText: true), findsOneWidget);
    expect(find.textContaining('Facts checked'), findsNothing);
  });

  testWidgets('if the policy cannot be read, the link is shown', (
    tester,
  ) async {
    setPhone(tester);
    await pumpApp(
      tester,
      overrides: [
        policyMarkdownProvider.overrideWith(
          (ref) async => throw StateError('no asset'),
        ),
      ],
    );
    GoRouterHelper(tester.element(find.byType(NavigationBar)))
        .push('/settings/privacy');
    await tester.pumpAndSettle();
    expect(find.text(privacyPolicyUrl), findsOneWidget);
  });
}
