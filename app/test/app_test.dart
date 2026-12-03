// The whole app: tabs, navigation, theme choice, screens (tasks C2, E, F).
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/theme/theme_choice.dart';

import 'helpers.dart';

const _tabs = ['Home', 'Library', 'Voices', 'Settings'];

ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CustomScrollView).hitTestable(),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  group('navigation (E2)', () {
    testWidgets('4 tabs in order, with icons; starts on Home', (tester) async {
      setPhone(tester);
      await pumpApp(tester);
      final bar = find.byType(NavigationBar);
      final labels = tester
          .widgetList<NavigationDestination>(
            find.descendant(
              of: bar,
              matching: find.byType(NavigationDestination),
            ),
          )
          .map((d) => d.label)
          .toList();
      expect(labels, _tabs);
      expect(
        find.descendant(of: bar, matching: find.byType(SvgPicture)),
        findsNWidgets(4),
      );
      expect(tester.widget<NavigationBar>(bar).selectedIndex, 0);
      expect(find.text('Turn a document into audio'), findsOneWidget);
    });

    testWidgets('tapping a tab shows its screen', (tester) async {
      setPhone(tester);
      await pumpApp(tester);
      await tapTab(tester, 'Library');
      expect(
        find.text('Your converted documents will appear here.'),
        findsOneWidget,
      );
      await tapTab(tester, 'Voices');
      expect(
        find.text('The voices you can listen with will appear here.'),
        findsOneWidget,
      );
      await tapTab(tester, 'Settings');
      expect(find.text('APPEARANCE'), findsOneWidget);
      await tapTab(tester, 'Home');
      expect(find.text('Turn a document into audio'), findsOneWidget);
    });

    testWidgets('scroll place is kept; tapping the open tab goes to the top', (
      tester,
    ) async {
      // A short phone, so Settings has to scroll.
      setPhone(tester, size: const Size(360, 320));
      await pumpApp(tester);
      await tapTab(tester, 'Settings');
      await tester.drag(
        find.byType(CustomScrollView).hitTestable(),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      final scrolled = _scroll(tester).pixels;
      expect(scrolled, greaterThan(0));

      await tapTab(tester, 'Home');
      await tapTab(tester, 'Settings');
      expect(_scroll(tester).pixels, scrolled);

      await tapTab(tester, 'Settings');
      expect(_scroll(tester).pixels, 0);
    });

    testWidgets('back goes to Home, then leaves the app', (tester) async {
      setPhone(tester);
      var left = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') left = true;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpApp(tester);
      await tapTab(tester, 'Library');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(left, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(left, isTrue);
    });

    testWidgets('screen readers hear the tabs and the selected one', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester);
      await pumpApp(tester);
      for (final (i, label) in _tabs.indexed) {
        final node = tester.getSemantics(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
        );
        expect(node.label, contains(label));
        expect(node, isSemantics(isSelected: i == 0));
      }
      semantics.dispose();
    });
  });

  group('theme (C2, F3)', () {
    testWidgets('a stored Dark gives a dark first frame', (tester) async {
      setPhone(tester);
      await pumpApp(tester, store: MemoryThemeChoiceStore(ThemeChoice.dark));
      expect(appBrightness(tester), Brightness.dark);
    });

    testWidgets('System follows the phone, live', (tester) async {
      setPhone(tester, brightness: Brightness.dark);
      await pumpApp(tester);
      expect(appBrightness(tester), Brightness.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(appBrightness(tester), Brightness.light);
    });

    testWidgets('Light ignores the phone', (tester) async {
      setPhone(tester, brightness: Brightness.dark);
      await pumpApp(tester, store: MemoryThemeChoiceStore(ThemeChoice.light));
      expect(appBrightness(tester), Brightness.light);
    });

    testWidgets('choosing in Settings changes the app and saves', (
      tester,
    ) async {
      setPhone(tester);
      final store = MemoryThemeChoiceStore();
      await pumpApp(tester, store: store);
      await tapTab(tester, 'Settings');
      expect(
        find.text('Follows your phone setting. Currently light.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(appBrightness(tester), Brightness.dark);
      expect(store.saved, ThemeChoice.dark);
      expect(
        find.text('Dark theme on. Easier on the eyes at night.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(appBrightness(tester), Brightness.light);
      expect(find.text('Light theme on.'), findsOneWidget);

      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(appBrightness(tester), Brightness.dark);
      expect(
        find.text('Follows your phone setting. Currently dark.'),
        findsOneWidget,
      );
      expect(store.saved, ThemeChoice.system);
    });

    testWidgets('theme options are one group of choices', (tester) async {
      final semantics = tester.ensureSemantics();
      setPhone(tester);
      await pumpApp(tester, store: MemoryThemeChoiceStore(ThemeChoice.dark));
      await tapTab(tester, 'Settings');
      expect(find.bySemanticsLabel('Theme'), findsOneWidget);
      for (final label in ['Light', 'Dark', 'System']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
            isButton: true,
            isInMutuallyExclusiveGroup: true,
            hasCheckedState: true,
            isChecked: label == 'Dark',
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    });
  });

  group('screens (F)', () {
    testWidgets('Home: name in both scripts, the card has two buttons', (
      tester,
    ) async {
      setPhone(tester);
      await pumpApp(tester);
      expect(find.text('Shravya'), findsOneWidget);
      expect(find.text('श्रव्य'), findsOneWidget);
      expect(find.text('Pick a file, choose a voice, listen.'), findsOneWidget);
      // ST-09 made the card work: only its two buttons can be tapped.
      final screen = find.byType(CustomScrollView).hitTestable();
      expect(
        find.descendant(
          of: screen,
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
        findsNWidgets(2),
      );
      expect(find.text('Choose a file'), findsOneWidget);
      expect(find.text('Paste text'), findsOneWidget);
    });

    testWidgets('Settings shows the version', (tester) async {
      setPhone(tester);
      await pumpApp(tester);
      await tapTab(tester, 'Settings');
      expect(find.text('Version 0.1.0 (1)'), findsOneWidget);
    });
  });
}
