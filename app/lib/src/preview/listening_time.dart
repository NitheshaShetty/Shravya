// The preview header's facts (ST-10 spec 4.2, Q2): pages by kind, sections,
// and the listening time from the spoken words.
import 'package:shravya_contracts/shravya_contracts.dart';

import '../../l10n/app_localizations.dart';

/// Normal speaking speed for the estimate (Q2). ST-14 divides by the speed.
const wordsPerMinute = 150;

final _spaces = RegExp(r'\s+');

int _wordsIn(String text) {
  final t = text.trim();
  return t.isEmpty ? 0 : t.split(_spaces).length;
}

/// Words that will be spoken: body blocks only (ST-01: other roles are
/// left out of speech).
int spokenWordsIn(Iterable<Block> blocks) => blocks
    .where((b) => b.role == BlockRole.body)
    .fold(0, (n, b) => n + _wordsIn(b.text));

/// "less than 1 min", "approx. 25 min", "approx. 3 h 10 min" (to the minute
/// under 1 hour, to 5 minutes from 1 hour).
String listeningTime(AppLocalizations l, int spokenWords) {
  final seconds = spokenWords * 60 / wordsPerMinute;
  if (seconds < 60) return l.listenLessThanMinute;
  var minutes = (seconds / 60).round();
  if (minutes < 60) return l.listenMinutes(minutes);
  minutes = (seconds / 300).round() * 5;
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? l.listenHours(h) : l.listenHoursMinutes(h, m);
}

/// "120 pages", "about 34 pages", "12 virtual pages".
String pageCount(AppLocalizations l, Manifest map) {
  final n = map.totals.pages;
  return switch (map.pageKind) {
    PageKind.pdf => l.previewPages(n),
    PageKind.approximate => l.previewPagesApprox(n),
    PageKind.virtual => l.previewPagesVirtual(n),
  };
}

/// "120 pages · 5 sections · approx. 3 h 10 min" (no sections: left out).
/// Each part keeps its words together (no-break spaces), so a long line
/// wraps between parts, never inside "3 h 10 min".
String headerLine(AppLocalizations l, Manifest map, int spokenWords) => [
  pageCount(l, map),
  if (map.totals.sections > 0) l.previewSections(map.totals.sections),
  listeningTime(l, spokenWords),
].map(keepTogether).join(' · ');

/// [text] with its spaces made no-break spaces.
String keepTogether(String text) => text.replaceAll(' ', ' ');
