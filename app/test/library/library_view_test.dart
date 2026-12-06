// ST-18 B3: the Library's filter, sort and search (plan 3.4, spec 4.4).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shravya/src/import/import_state.dart';
import 'package:shravya/src/import/quick_check.dart';
import 'package:shravya/src/library/library.dart';
import 'package:shravya/src/library/library_store.dart';
import 'package:shravya/src/library/library_view.dart';
import 'package:shravya/src/resume/kept_document.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../import/fakes.dart';

DateTime day(int d) => DateTime.utc(2026, 12, d);

LibraryItem make(
  String id, {
  required int added,
  int? played,
  String? title,
  bool favourite = false,
  bool? finished,
}) => LibraryItem(
  ready: ImportReady(
    ImportInfo(name: '$id.pdf', sizeBytes: 10, type: DocType.pdf, id: id),
    3,
    1,
    null,
    100,
  ),
  info: ItemInfo(
    added: day(added),
    pages: 3,
    pageKind: PageKind.pdf,
    title: title,
    favourite: favourite,
    lastPlayed: played == null ? null : day(played),
  ),
  place: finished == null
      ? null
      : SavedPlace(
          Position(
            documentId: id,
            fingerprint: 'f',
            block: 'p1-b1',
            offset: 0,
            page: 1,
            section: null,
            updatedAt: '2026-12-06T00:00:00Z',
          ),
          const WholeScope(),
          finished: finished,
        ),
);

final items = [
  make('a', added: 1, played: 4, title: 'Résumé tips', finished: true),
  make('b', added: 2, title: 'Budget 2027', favourite: true),
  make('c', added: 3, played: 5, title: 'Café menu', favourite: true),
  make('d', added: 4, title: 'Notes', finished: false),
  make('e', added: 5, played: 2, title: 'Straße guide', finished: true),
];

List<String> ids(List<LibraryItem> list) => [for (final i in list) i.id];

List<String> shown({
  LibraryFilter filter = LibraryFilter.all,
  LibrarySort sort = LibrarySort.played,
  String search = '',
}) => ids(
  shownItems(items, LibraryView(filter: filter, sort: sort, search: search)),
);

void main() {
  group('sort', () {
    test('recently played: newest played, then never played newest added', () {
      expect(shown(), ['c', 'a', 'e', 'd', 'b']);
    });

    test('recently added: newest added first', () {
      expect(shown(sort: LibrarySort.added), ['e', 'd', 'c', 'b', 'a']);
    });

    test('a tie keeps a fixed order', () {
      final twins = [make('y', added: 1), make('x', added: 1)];
      expect(ids(shownItems(twins, const LibraryView())), ['x', 'y']);
    });
  });

  group('filters', () {
    test('all', () => expect(shown(), hasLength(5)));
    test('completed: listened to the end', () {
      expect(shown(filter: LibraryFilter.completed), ['a', 'e']);
    });
    test('favorites', () {
      expect(shown(filter: LibraryFilter.favorites), ['c', 'b']);
    });
    test('processing: no library item (the import has its own row)', () {
      expect(shown(filter: LibraryFilter.processing), isEmpty);
    });
  });

  group('search', () {
    test('any part of the title', () {
      expect(shown(search: 'get'), ['b']);
      expect(shown(search: 'u'), ['c', 'a', 'e', 'b']);
    });
    test('case ignored', () => expect(shown(search: 'NOTES'), ['d']));
    test('accents ignored, both ways', () {
      expect(shown(search: 'resume'), ['a']);
      expect(shown(search: 'RÉSUMÉ'), ['a']);
      expect(shown(search: 'cafe'), ['c']);
      expect(shown(search: 'strasse'), ['e']);
    });
    test('an accent typed as a separate mark', () {
      expect(shown(search: 'café'), ['c']);
    });
    test('the renamed title, not the file name', () {
      expect(shown(search: 'a.pdf'), isEmpty);
    });
    test('blank: everything; spaces around are ignored', () {
      expect(shown(search: '   '), hasLength(5));
      expect(shown(search: ' notes '), ['d']);
    });
    test('nothing found', () => expect(shown(search: 'zzz'), isEmpty));
    test('the fold', () {
      expect(foldText('Ångström Œuvre ŁÓDŹ'), 'angstrom oeuvre lodz');
    });
  });

  test('filter, sort and search together', () {
    expect(
      shown(
        filter: LibraryFilter.completed,
        sort: LibrarySort.added,
        search: 'S',
      ),
      ['e', 'a'],
    );
    expect(shown(filter: LibraryFilter.favorites, search: 'cafe'), ['c']);
  });

  group('providers', () {
    ProviderContainer make0([
      ImportState import = const ImportIdle(),
      LibrarySortStore? sorts,
    ]) {
      final c = ProviderContainer(
        overrides: [
          startLibraryProvider.overrideWithValue(items),
          ...fixedImport(import),
          if (sorts != null) librarySortStoreProvider.overrideWithValue(sorts),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('the shown list follows the view and the library', () {
      final c = make0();
      final view = c.read(libraryViewProvider.notifier);
      expect(ids(c.read(libraryShownProvider)), ['c', 'a', 'e', 'd', 'b']);
      view.setFilter(LibraryFilter.favorites);
      view.setSearch('bud');
      expect(ids(c.read(libraryShownProvider)), ['b']);
      c.read(libraryProvider.notifier).state = [
        ...items.where((i) => i.id != 'b'),
      ];
      expect(c.read(libraryShownProvider), isEmpty);
    });

    test('a sort change is saved; the same sort is not', () {
      final store = MemoryLibrarySortStore();
      final c = make0(const ImportIdle(), store);
      c.read(libraryViewProvider.notifier).setSort(LibrarySort.played);
      expect(store.saved, isNull);
      c.read(libraryViewProvider.notifier).setSort(LibrarySort.added);
      expect(store.saved, LibrarySort.added);
      expect(c.read(libraryViewProvider).sort, LibrarySort.added);
    });

    test('the kept sort is the first one; the search starts empty', () {
      final c = make0(
        const ImportIdle(),
        MemoryLibrarySortStore(LibrarySort.added),
      );
      expect(
        c.read(libraryViewProvider),
        const LibraryView(sort: LibrarySort.added),
      );
    });

    group('the import being read', () {
      const reading = ImportReading(
        ImportInfo(name: 'Annual report.pdf', sizeBytes: 9, type: DocType.pdf),
        page: 12,
        pageCount: 120,
      );

      test('shown under All and Processing only', () {
        final c = make0(reading);
        final view = c.read(libraryViewProvider.notifier);
        expect(c.read(libraryProcessingProvider), reading);
        view.setFilter(LibraryFilter.processing);
        expect(c.read(libraryProcessingProvider), reading);
        view.setFilter(LibraryFilter.completed);
        expect(c.read(libraryProcessingProvider), isNull);
        view.setFilter(LibraryFilter.favorites);
        expect(c.read(libraryProcessingProvider), isNull);
      });

      test('the search applies to its name', () {
        final c = make0(reading);
        c.read(libraryViewProvider.notifier).setSearch('annual');
        expect(c.read(libraryProcessingProvider), reading);
        c.read(libraryViewProvider.notifier).setSearch('budget');
        expect(c.read(libraryProcessingProvider), isNull);
      });

      test('none when no import is being read', () {
        expect(make0().read(libraryProcessingProvider), isNull);
      });
    });
  });

  group('the sort on the phone (shared_preferences)', () {
    void useStorage(Map<String, Object> data) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(data);
    }

    test('Recently played when nothing is kept', () async {
      useStorage({});
      expect((await PrefsLibrarySortStore.open()).initial, LibrarySort.played);
    });

    test('a chosen sort is there after a restart', () async {
      useStorage({});
      final first = ProviderContainer(
        overrides: [
          librarySortStoreProvider.overrideWithValue(
            await PrefsLibrarySortStore.open(),
          ),
        ],
      );
      first.read(libraryViewProvider.notifier).setSort(LibrarySort.added);
      await Future<void>.delayed(Duration.zero);
      first.dispose();
      final again = await PrefsLibrarySortStore.open();
      expect(again.initial, LibrarySort.added);
    });

    test('an unknown kept value: Recently played', () async {
      useStorage({PrefsLibrarySortStore.key: 'title'});
      expect((await PrefsLibrarySortStore.open()).initial, LibrarySort.played);
    });
  });
}
