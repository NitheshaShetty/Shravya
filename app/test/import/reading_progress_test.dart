// The progress while reading (ST-20 spec 4.2, plan 3.3, task B1).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/l10n/app_localizations.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/import/reading_progress.dart';
import 'package:shravya/src/library/library_item_card.dart';
import 'package:shravya/src/theme/app_theme.dart';

const pdf = ImportInfo(
  name: 'Annual report.pdf',
  sizeBytes: 9,
  type: DocType.pdf,
);
const txt = ImportInfo(name: 'Notes', sizeBytes: 9, type: DocType.txt);

ImportReading at(int page, int count, [ImportInfo info = pdf]) =>
    ImportReading(info, page: page, pageCount: count);

Future<void> pumpIt(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildTheme(Brightness.light),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  ),
);

LinearProgressIndicator bar(WidgetTester tester) =>
    tester.widget(find.byType(LinearProgressIndicator));

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the line', () {
    test('before the page count: Preparing', () {
      expect(readingLine(l10n, at(0, 0)), 'Preparing document...');
      expect(readingLine(l10n, at(0, 0, txt)), 'Preparing document...');
    });

    test('PDF and Word: the page', () {
      expect(readingLine(l10n, at(12, 120)), 'Reading page 12 of 120');
    });

    test('text: no page, since the total is an estimate', () {
      expect(readingLine(l10n, at(12, 120, txt)), 'Reading...');
    });
  });

  group('the share', () {
    test('null before the page count, then page / count', () {
      expect(readingShare(at(0, 0)), isNull);
      expect(readingShare(at(30, 120)), 0.25);
      expect(readingShare(at(130, 120)), 1.0);
    });
  });

  group('the screen reader hears only quarters', () {
    test('Reading..., then 25, 50, 75', () {
      final heard = <String>{
        for (var p = 0; p <= 120; p++) readingSpoken(l10n, at(p, 120)),
      };
      expect(heard, {
        'Reading...',
        'Reading, 25 percent',
        'Reading, 50 percent',
        'Reading, 75 percent',
      });
      expect(readingSpoken(l10n, at(0, 0)), 'Reading...');
      expect(readingSpoken(l10n, at(29, 120)), 'Reading...');
      expect(readingSpoken(l10n, at(30, 120)), 'Reading, 25 percent');
      expect(readingSpoken(l10n, at(120, 120)), 'Reading, 75 percent');
    });
  });

  testWidgets('the import screen form: the line, then the bar', (tester) async {
    await pumpIt(tester, ReadingProgress(at(12, 120)));
    expect(find.text('Reading page 12 of 120'), findsOneWidget);
    expect(bar(tester).value, closeTo(0.1, 1e-9));
    final line = tester.getTopLeft(find.text('Reading page 12 of 120'));
    expect(
      line.dy,
      lessThan(tester.getTopLeft(find.byType(LinearProgressIndicator)).dy),
    );
  });

  testWidgets('before the page count: a moving bar', (tester) async {
    await pumpIt(tester, ReadingProgress(at(0, 0)));
    expect(find.text('Preparing document...'), findsOneWidget);
    expect(bar(tester).value, isNull);
  });

  testWidgets('the screen reader gets one live label, not the page line', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpIt(tester, ReadingProgress(at(31, 120)));
    expect(find.bySemanticsLabel('Reading, 25 percent'), findsOneWidget);
    expect(find.bySemanticsLabel('Reading page 31 of 120'), findsNothing);
    final node = tester.getSemantics(
      find.bySemanticsLabel('Reading, 25 percent'),
    );
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('the Library card: the bar, then the line', (tester) async {
    await pumpIt(tester, ProcessingCard(import: at(12, 120), onTap: () {}));
    expect(find.text('Reading page 12 of 120'), findsOneWidget);
    final line = tester.getTopLeft(find.text('Reading page 12 of 120'));
    expect(
      line.dy,
      greaterThan(tester.getTopLeft(find.byType(LinearProgressIndicator)).dy),
    );
  });
}
