// ST-18 C2: what each Library card says (spec 4.3.4): the place line, the
// status, the progress and the date added, in each state.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shravya/l10n/app_localizations_en.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library_lines.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

final l = AppLocalizationsEn();

Section sec(String id, String title, int page, {int level = 1}) => Section(
  id: id,
  title: title,
  level: level,
  parent: null,
  startBlock: 'p$page-b1',
  startPage: page,
);

final facts = LibraryFacts(
  sections: [
    sec('s1', '1. Intro', 1),
    sec('s2', '2. Plan', 10),
    sec('s2a', '2.1 Detail', 15, level: 2),
    sec('s3', '3. Pricing', 41),
  ],
);

SavedPlace placeAt(
  int page, {
  String? section,
  bool finished = false,
  Scope scope = const WholeScope(),
}) => SavedPlace(
  Position(
    documentId: 'x',
    fingerprint: 'f',
    block: 'p$page-b1',
    offset: 0,
    page: page,
    section: section,
    updatedAt: '2026-12-06T00:00:00Z',
  ),
  scope,
  finished: finished,
);

LibraryItem item({
  SavedPlace? place,
  Scope scope = const WholeScope(),
  PageKind kind = PageKind.pdf,
  int pages = 120,
  DocType type = DocType.pdf,
}) => LibraryItem(
  ready: ImportReady(
    ImportInfo(name: 'x.pdf', sizeBytes: 1, type: type, id: 'x'),
    pages,
    4,
    null,
    100,
  ),
  info: ItemInfo(added: DateTime(2026, 12, 1), pages: pages, pageKind: kind),
  scope: scope,
  place: place,
);

void main() {
  // The app's localization delegates do this at start.
  setUpAll(() => initializeDateFormatting('en'));

  group('the place line and status', () {
    test('not started', () {
      final r = libraryLines(l, item(), facts);
      expect(r.place, 'Not started · 120 pages');
      expect(r.status, 'Not started');
      expect(r.progress, 0);
      expect(r.finished, isFalse);
    });

    test('reading, in a section', () {
      final r = libraryLines(l, item(place: placeAt(42, section: 's3')), facts);
      expect(r.place, '3. Pricing, page 42 of 120');
      expect(r.status, 'Resume from 3. Pricing');
      expect(r.progress, closeTo(42 / 120, 1e-9));
    });

    test('no sections: the page', () {
      final r = libraryLines(l, item(place: placeAt(42)), const LibraryFacts());
      expect(r.place, 'Page 42 of 120');
      expect(r.status, 'Resume from page 42');
    });

    test('section titles not read yet: the page, for now', () {
      final r = libraryLines(
        l,
        item(place: placeAt(42, section: 's3')),
        const LibraryFacts(),
      );
      expect(r.place, 'Page 42 of 120');
    });

    test('finished: Completed, the bar full', () {
      final r = libraryLines(
        l,
        item(place: placeAt(120, section: 's3', finished: true)),
        facts,
      );
      expect(r.status, 'Completed');
      expect(r.progress, 1);
      expect(r.finished, isTrue);
    });

    test('DOCX: approximate pages', () {
      final kind = PageKind.approximate;
      expect(
        libraryLines(l, item(kind: kind, type: DocType.docx), facts).place,
        'Not started · about 120 pages',
      );
      expect(
        libraryLines(
          l,
          item(
            kind: kind,
            place: placeAt(12, section: 's2'),
          ),
          facts,
        ).place,
        '2. Plan, page 12 of about 120',
      );
      expect(
        libraryLines(l, item(kind: kind, place: placeAt(12)), facts).place,
        'Page 12 of about 120',
      );
    });

    test('TXT: virtual pages', () {
      final kind = PageKind.virtual;
      expect(
        libraryLines(
          l,
          item(kind: kind, pages: 1, type: DocType.txt),
          facts,
        ).place,
        'Not started · 1 virtual page',
      );
      expect(
        libraryLines(
          l,
          item(
            kind: kind,
            place: placeAt(3, section: 's1'),
          ),
          facts,
        ).place,
        '1. Intro, virtual page 3 of 120',
      );
      expect(
        libraryLines(l, item(kind: kind, place: placeAt(3)), facts).place,
        'Virtual page 3 of 120',
      );
    });
  });

  group('a "Start from" choice', () {
    test('a section only: its name, progress inside it', () {
      // 2. Plan runs from page 10 to 40 (2.1 is inside it).
      const scope = SectionOnlyScope('s2');
      expect(libraryLines(l, item(scope: scope), facts).place, '2. Plan only');
      final r = libraryLines(
        l,
        item(
          scope: scope,
          place: placeAt(25, section: 's2a', scope: scope),
        ),
        facts,
      );
      expect(r.place, '2. Plan only');
      expect(r.status, 'Resume from 2.1 Detail');
      expect(r.progress, closeTo(16 / 31, 1e-9));
    });

    test('the last section runs to the end', () {
      const scope = SectionOnlyScope('s3');
      final r = libraryLines(
        l,
        item(
          scope: scope,
          place: placeAt(80, section: 's3', scope: scope),
        ),
        facts,
      );
      expect(r.progress, closeTo(40 / 80, 1e-9));
    });

    test('a page range, and one page', () {
      const range = PageRangeScope(10, 25);
      final r = libraryLines(
        l,
        item(
          scope: range,
          place: placeAt(13, scope: range),
        ),
        facts,
      );
      expect(r.place, 'Pages 10 to 25 only');
      expect(r.progress, closeTo(4 / 16, 1e-9));
      expect(
        libraryLines(l, item(scope: const PageRangeScope(7, 7)), facts).place,
        'Page 7 only',
      );
    });

    test('a section not in the map: the place as usual', () {
      final r = libraryLines(
        l,
        item(scope: const SectionOnlyScope('gone'), place: placeAt(5)),
        facts,
      );
      expect(r.place, 'Page 5 of 120');
    });
  });

  group('date added', () {
    final now = DateTime(2026, 12, 6, 9);
    String added(DateTime d, {bool spoken = false}) =>
        addedLine(l, d, now, spoken: spoken);

    test('today and yesterday', () {
      expect(added(DateTime(2026, 12, 6, 0, 5)), 'Added today');
      expect(added(DateTime(2026, 12, 5, 23, 59)), 'Added yesterday');
      expect(added(DateTime(2026, 12, 6), spoken: true), 'added today');
      expect(added(DateTime(2026, 12, 5), spoken: true), 'added yesterday');
    });

    test('this year: day and month', () {
      expect(added(DateTime(2026, 12, 4)), 'Added 4 Dec');
      expect(added(DateTime(2026, 3, 15)), 'Added 15 Mar');
      expect(added(DateTime(2026, 3, 15), spoken: true), 'added 15 March');
    });

    test('another year: with the year', () {
      expect(added(DateTime(2025, 12, 31)), 'Added 31 Dec 2025');
      expect(
        added(DateTime(2025, 12, 31), spoken: true),
        'added 31 December 2025',
      );
    });

    test('a UTC date is shown in local time', () {
      final local = DateTime(2026, 12, 6, 12);
      expect(added(local.toUtc()), 'Added today');
    });
  });
}
