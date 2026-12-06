// What each Library card says (ST-18 spec 4.3.4, plan 3.4): the place and
// voice line, the progress, the status and the date added. The section
// titles come from each item's map, read when its card is first built and
// kept (`libraryFactsProvider`), so a start with 200 items reads no map.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';
import '../import/import_controller.dart';
import '../voices/saved_voice.dart';
import 'library_store.dart';

/// What a card reads from its folder: the sections and its own voice.
@immutable
class LibraryFacts {
  const LibraryFacts({this.sections = const [], this.voice});

  final List<Section> sections;
  final SavedVoice? voice;

  Section? section(String? id) =>
      id == null ? null : sections.where((s) => s.id == id).firstOrNull;
}

/// Read once per item and kept; a map that can't be read has no sections.
final libraryFactsProvider = FutureProvider.family<LibraryFacts, String>((
  ref,
  id,
) async {
  final f = ref.read(importStoreProvider).folder(id);
  var sections = const <Section>[];
  try {
    final json = await f.manifest.readAsString();
    sections = await compute(_sections, json);
  } on Object {
    // Listed without section titles.
  }
  SavedVoice? voice;
  try {
    voice = await f.readVoice();
  } on Object {
    voice = null;
  }
  return LibraryFacts(sections: sections, voice: voice);
});

List<Section> _sections(String json) {
  final list = (jsonDecode(json) as Map<String, dynamic>)['sections'];
  if (list is! List) return const [];
  return [
    for (final s in list) Section.fromJson((s as Map).cast<String, dynamic>()),
  ];
}

/// The lines of one card.
@immutable
class LibraryLines {
  const LibraryLines({
    required this.place,
    required this.status,
    required this.progress,
    required this.finished,
  });

  /// "3. Pricing, page 42 of 120", "Pages 10 to 25 only", "Not started ·
  /// 120 pages"; the voice is added after.
  final String place;

  /// "Resume from 3. Pricing", "Not started", "Completed".
  final String status;

  /// 0 to 1.
  final double progress;
  final bool finished;
}

LibraryLines libraryLines(
  AppLocalizations l,
  LibraryItem item,
  LibraryFacts facts,
) {
  final info = item.info;
  final count = info.pages;
  final saved = item.place;
  final at = saved?.position;
  final finished = saved?.finished ?? false;

  // The "Start from" choice, and the pages it covers.
  var first = 1, last = count;
  String? choice;
  switch (item.scope) {
    case SectionOnlyScope(:final section):
      final s = facts.section(section);
      if (s != null) {
        choice = l.libraryScopeSection(s.title);
        first = s.startPage;
        last = _sectionEnd(facts.sections, s, count);
      }
    case PageRangeScope(:final startPage, :final endPage):
      final end = endPage;
      choice = startPage == end
          ? l.libraryScopePage(startPage)
          : l.libraryScopePages(startPage, end);
      first = startPage;
      last = end;
    case _:
      break;
  }

  final sectionTitle = facts.section(at?.section)?.title;
  final String place;
  if (choice != null) {
    place = choice;
  } else if (at == null) {
    place = l.libraryNotStartedLine(_pages(l, info.pageKind, count));
  } else if (sectionTitle != null) {
    place = switch (info.pageKind) {
      PageKind.pdf => l.libraryPlacePdf(sectionTitle, at.page, count),
      PageKind.approximate => l.libraryPlaceApprox(
        sectionTitle,
        at.page,
        count,
      ),
      PageKind.virtual => l.libraryPlaceVirtual(sectionTitle, at.page, count),
    };
  } else {
    place = _pageOf(l, info.pageKind, at.page, count);
  }

  final String status;
  if (finished) {
    status = l.libraryCompleted;
  } else if (at == null) {
    status = l.libraryNotStarted;
  } else if (sectionTitle != null) {
    status = l.libraryResumeFrom(sectionTitle);
  } else {
    status = l.libraryResumeFromPage(at.page);
  }

  final double progress;
  if (finished) {
    progress = 1;
  } else if (at == null || last < first) {
    progress = 0;
  } else {
    progress = ((at.page - first + 1) / (last - first + 1)).clamp(0.0, 1.0);
  }
  return LibraryLines(
    place: place,
    status: status,
    progress: progress,
    finished: finished,
  );
}

/// The section's last page from the map alone: the page before the next
/// section at its level or higher starts (ST-11's exact end needs the text;
/// for a progress bar this is close enough).
int _sectionEnd(List<Section> sections, Section s, int count) {
  final at = sections.indexWhere((x) => x.id == s.id);
  for (var i = at + 1; at >= 0 && i < sections.length; i++) {
    if (sections[i].level <= s.level) {
      final end = sections[i].startPage - 1;
      return end < s.startPage ? s.startPage : end;
    }
  }
  return count;
}

String _pages(AppLocalizations l, PageKind kind, int count) => switch (kind) {
  PageKind.pdf => l.libraryPagesPdf(count),
  PageKind.approximate => l.libraryPagesApprox(count),
  PageKind.virtual => l.libraryPagesVirtual(count),
};

String _pageOf(AppLocalizations l, PageKind kind, int page, int count) =>
    switch (kind) {
      PageKind.pdf => l.readingPageOf(page, count),
      PageKind.approximate => l.readingPageOfApprox(page, count),
      PageKind.virtual => l.readingPageOfVirtual(page, count),
    };

/// "Added today", "Added yesterday", "Added 5 Dec", "Added 5 Dec 2025";
/// [spoken] gives the screen reader's words ("added 5 December").
String addedLine(
  AppLocalizations l,
  DateTime added,
  DateTime now, {
  bool spoken = false,
}) {
  final a = added.toLocal(), n = now.toLocal();
  final day = DateTime(a.year, a.month, a.day);
  final today = DateTime(n.year, n.month, n.day);
  // Rounded: a day with a clock change is 23 or 25 hours.
  final days = (today.difference(day).inHours / 24).round();
  if (days == 0) {
    return spoken ? l.libraryAddedTodaySpoken : l.libraryAddedToday;
  }
  if (days == 1) {
    return spoken ? l.libraryAddedYesterdaySpoken : l.libraryAddedYesterday;
  }
  final month = spoken ? 'MMMM' : 'MMM';
  final pattern = a.year == n.year ? 'd $month' : 'd $month y';
  final date = DateFormat(pattern, l.localeName).format(a);
  return spoken ? l.libraryAddedSpoken(date) : l.libraryAdded(date);
}
