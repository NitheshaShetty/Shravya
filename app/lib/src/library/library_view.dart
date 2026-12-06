// What the Library shows (ST-18 plan 3.4, spec 4.4): the filter, the sort
// (kept on the phone) and the search text, and the list worked out from
// the library and these three.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../import/import_controller.dart';
import '../import/import_state.dart';
import 'library.dart';
import 'library_store.dart';

enum LibraryFilter { all, processing, completed, favorites }

enum LibrarySort { played, added }

/// Reads a kept sort; anything unknown is Recently played, the default.
LibrarySort librarySortFrom(String? name) => LibrarySort.values.firstWhere(
  (s) => s.name == name,
  orElse: () => LibrarySort.played,
);

abstract interface class LibrarySortStore {
  LibrarySort get initial;
  Future<void> save(LibrarySort sort);
}

class PrefsLibrarySortStore implements LibrarySortStore {
  PrefsLibrarySortStore._(this._prefs);

  static const key = 'library_sort';

  final SharedPreferencesWithCache _prefs;

  /// Opens the store. If it can't be opened, the sort is kept for this run
  /// only.
  static Future<LibrarySortStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {key}),
      );
      return PrefsLibrarySortStore._(prefs);
    } catch (_) {
      return MemoryLibrarySortStore();
    }
  }

  @override
  LibrarySort get initial {
    try {
      return librarySortFrom(_prefs.getString(key));
    } catch (_) {
      return LibrarySort.played;
    }
  }

  @override
  Future<void> save(LibrarySort sort) => _prefs.setString(key, sort.name);
}

class MemoryLibrarySortStore implements LibrarySortStore {
  MemoryLibrarySortStore([this.initial = LibrarySort.played]);

  @override
  final LibrarySort initial;

  LibrarySort? saved;

  @override
  Future<void> save(LibrarySort sort) async => saved = sort;
}

final librarySortStoreProvider = Provider<LibrarySortStore>(
  (ref) => MemoryLibrarySortStore(),
);

@immutable
class LibraryView {
  const LibraryView({
    this.filter = LibraryFilter.all,
    this.sort = LibrarySort.played,
    this.search = '',
  });

  final LibraryFilter filter;
  final LibrarySort sort;

  /// Not kept across restarts (spec 4.4.4).
  final String search;

  LibraryView copyWith({
    LibraryFilter? filter,
    LibrarySort? sort,
    String? search,
  }) => LibraryView(
    filter: filter ?? this.filter,
    sort: sort ?? this.sort,
    search: search ?? this.search,
  );

  @override
  bool operator ==(Object other) =>
      other is LibraryView &&
      other.filter == filter &&
      other.sort == sort &&
      other.search == search;

  @override
  int get hashCode => Object.hash(filter, sort, search);
}

final libraryViewProvider =
    NotifierProvider<LibraryViewController, LibraryView>(
      LibraryViewController.new,
    );

class LibraryViewController extends Notifier<LibraryView> {
  @override
  LibraryView build() =>
      LibraryView(sort: ref.read(librarySortStoreProvider).initial);

  void setFilter(LibraryFilter filter) =>
      state = state.copyWith(filter: filter);

  void setSearch(String text) => state = state.copyWith(search: text);

  void setSort(LibrarySort sort) {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    ref.read(librarySortStoreProvider).save(sort);
  }
}

/// The items shown, in order (spec 4.4.3: filter, sort and search together).
final libraryShownProvider = Provider<List<LibraryItem>>(
  (ref) =>
      shownItems(ref.watch(libraryProvider), ref.watch(libraryViewProvider)),
);

/// The import being read now, when the filter and search show it (plan 3.3,
/// spec 4.4.2); else null.
final libraryProcessingProvider = Provider<ImportReading?>((ref) {
  final import = ref.watch(importControllerProvider);
  final view = ref.watch(libraryViewProvider);
  if (import is! ImportReading) return null;
  if (view.filter != LibraryFilter.all &&
      view.filter != LibraryFilter.processing) {
    return null;
  }
  return matchesSearch(import.info.name, view.search) ? import : null;
});

List<LibraryItem> shownItems(List<LibraryItem> items, LibraryView view) {
  final shown = [
    for (final i in items)
      if (_inFilter(i, view.filter) && matchesSearch(i.title, view.search)) i,
  ];
  shown.sort(switch (view.sort) {
    LibrarySort.added => _byAdded,
    LibrarySort.played => _byPlayed,
  });
  return shown;
}

bool _inFilter(LibraryItem i, LibraryFilter filter) => switch (filter) {
  LibraryFilter.all => true,
  // Library items are all Ready; the import being read is its own row.
  LibraryFilter.processing => false,
  LibraryFilter.completed => i.place?.finished ?? false,
  LibraryFilter.favorites => i.info.favourite,
};

/// Newest added first; the id keeps the order fixed on a tie.
int _byAdded(LibraryItem a, LibraryItem b) {
  final c = b.info.added.compareTo(a.info.added);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Newest played first; never played after, newest added first.
int _byPlayed(LibraryItem a, LibraryItem b) {
  final pa = a.info.lastPlayed, pb = b.info.lastPlayed;
  if (pa != null && pb != null) {
    final c = pb.compareTo(pa);
    if (c != 0) return c;
  } else if (pa != null) {
    return -1;
  } else if (pb != null) {
    return 1;
  }
  return _byAdded(a, b);
}

/// True when [title] holds [search], ignoring case and accents. An empty
/// search matches everything.
bool matchesSearch(String title, String search) {
  final s = foldText(search.trim());
  return s.isEmpty || foldText(title).contains(s);
}

/// Lower case, with Latin accents removed ("Résumé" → "resume").
String foldText(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    // A letter typed as letter plus accent mark: the mark is dropped.
    if (rune >= 0x300 && rune <= 0x36F) continue;
    final ch = String.fromCharCode(rune);
    out.write(_plain[ch] ?? ch);
  }
  return out.toString();
}

/// Latin letters with accents, lower case, and their plain letters.
final Map<String, String> _plain = () {
  const groups = {
    'a': 'àáâãäåāăą',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħ',
    'i': 'ìíîïĩīĭįı',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņňŉ',
    'o': 'òóôõöøōŏő',
    'r': 'ŕŗř',
    's': 'śŝşšș',
    't': 'ţťŧț',
    'u': 'ùúûüũūŭůűų',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
    'ae': 'æ',
    'oe': 'œ',
    'ss': 'ß',
  };
  return {
    for (final MapEntry(key: plain, value: accented) in groups.entries)
      for (final ch in accented.split('')) ch: plain,
  };
}();
