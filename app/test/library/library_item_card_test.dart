// ST-18 C2: the Library item card (spec 4.3.4, plan 3.5): what it shows,
// its colours when finished, the screen-reader item, and More on its own.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya/src/theme/app_theme.dart';
import 'package:shravya/src/theme/tokens.dart';
import 'package:shravya/src/voices/saved_voice.dart';
import 'package:shravya/src/voices/voice_state.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../voices/fake_engine.dart';
import 'library_lines_test.dart' show facts, placeAt;

final aditi = voice('Aditi', 'en-IN', name: 'Aditi', quality: 'very high');
final ravi = voice('Ravi', 'en-IN', name: 'Ravi', quality: 'high');
final now = DateTime(2026, 12, 6, 9);

LibraryItem card({
  SavedPlace? place,
  bool favourite = false,
  DocType type = DocType.pdf,
  String title = 'Q3 Product Spec',
  DateTime? added,
}) => LibraryItem(
  ready: ImportReady(
    ImportInfo(name: 'q3.pdf', sizeBytes: 1, type: type, id: 'q3'),
    120,
    4,
    null,
    100,
  ),
  info: ItemInfo(
    added: added ?? DateTime(2026, 12, 5),
    pages: 120,
    pageKind: PageKind.pdf,
    language: 'en',
    title: title,
    favourite: favourite,
  ),
  place: place,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    LibraryItem item, {
    bool open = false,
    VoidCallback? onTap,
    VoidCallback? onMore,
    LibraryFacts? with_,
    Brightness brightness = Brightness.light,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          voiceEngineProvider.overrideWithValue(FakeEngine([aditi, ravi])),
          defaultVoiceStoreProvider.overrideWithValue(
            MemoryDefaultVoiceStore(),
          ),
          phoneLocaleProvider.overrideWithValue('en-IN'),
          libraryClockProvider.overrideWithValue(() => now),
          libraryFactsProvider.overrideWith((ref, id) async => with_ ?? facts),
        ],
        child: MaterialApp(
          theme: buildTheme(brightness),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: LibraryItemCard(
                item: item,
                open: open,
                onTap: onTap ?? () {},
                onMore: onMore,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('place and voice, status, date added', (tester) async {
    await pump(tester, card(place: placeAt(42, section: 's3')));
    expect(find.text('3. Pricing, page 42 of 120 · Aditi'), findsOneWidget);
    expect(find.text('Resume from 3. Pricing'), findsOneWidget);
    expect(find.text('Added yesterday'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(42 / 120, 1e-9));
    expect(bar.color, ShravyaColors.light.selectedOutline);
  });

  testWidgets('never played', (tester) async {
    await pump(tester, card(added: DateTime(2026, 3, 2)));
    expect(find.text('Not started · 120 pages · Aditi'), findsOneWidget);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.text('Added 2 Mar'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('finished: Completed in green, the bar full ($b)', (
      tester,
    ) async {
      await pump(
        tester,
        card(place: placeAt(120, section: 's3', finished: true)),
        brightness: b,
      );
      final green = b == Brightness.light
          ? ShravyaColors.light.done
          : ShravyaColors.dark.done;
      final status = tester.widget<Text>(find.text('Completed'));
      expect(status.style!.color, green);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect((bar.value, bar.color), (1.0, green));
    });
  }

  testWidgets('DOCX and TXT badges', (tester) async {
    await pump(tester, card(type: DocType.docx));
    expect(find.text('DOCX'), findsOneWidget);
    await pump(tester, card(type: DocType.txt));
    expect(find.text('TXT'), findsOneWidget);
  });

  testWidgets("the item's own voice", (tester) async {
    await pump(
      tester,
      card(),
      with_: LibraryFacts(
        sections: facts.sections,
        voice: const SavedVoice(id: 'Ravi', locale: 'en-IN', name: 'Ravi'),
      ),
    );
    expect(find.text('Not started · 120 pages · Ravi'), findsOneWidget);
  });

  testWidgets('favourite and open', (tester) async {
    await pump(tester, card(favourite: true), open: true);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    await pump(tester, card());
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.text('Open'), findsNothing);
  });

  testWidgets('one screen-reader item; More on its own', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0, mores = 0;
    await pump(
      tester,
      card(place: placeAt(42, section: 's3'), favourite: true),
      open: true,
      onTap: () => taps++,
      onMore: () => mores++,
    );
    final item = find.bySemanticsLabel(
      'Q3 Product Spec, PDF, 3. Pricing, page 42 of 120, voice Aditi, '
      'Resume from 3. Pricing, added yesterday, favourite, open',
    );
    expect(item, findsOneWidget);
    final node = tester.getSemantics(item);
    expect(node.hint, 'Opens the text.');
    tester.semantics.tap(
      find.semantics.byLabel(RegExp('^Q3 Product Spec, PDF')),
    );
    expect(taps, 1);
    // The button's tooltip is what a screen reader says for it.
    final more = find.semantics.byPredicate(
      (n) => n.tooltip == 'More options for Q3 Product Spec',
    );
    expect(more, findsOne);
    tester.semantics.tap(more);
    expect((taps, mores), (1, 1));
    // A long press opens the menu too.
    await tester.longPress(
      find.textContaining('Q3 Product Spec', findRichText: true).last,
    );
    expect(mores, 2);
    semantics.dispose();
  });

  testWidgets('no More button until there is a menu', (tester) async {
    await pump(tester, card());
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });

  testWidgets('a long title: two lines, then …', (tester) async {
    final long = 'A very long title ' * 12;
    await pump(tester, card(title: long));
    final title = tester.widget<RichText>(
      find.textContaining('A very long title', findRichText: true).last,
    );
    expect(title.maxLines, 2);
    expect(title.overflow, TextOverflow.ellipsis);
  });

  testWidgets('200% text: nothing overflows', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pump(
      tester,
      card(place: placeAt(42, section: 's3'), favourite: true),
      open: true,
      onMore: () {},
    );
    expect(tester.takeException(), isNull);
  });
}
