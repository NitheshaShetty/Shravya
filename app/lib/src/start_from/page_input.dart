// The page-input check of the "Start from" card (ST-11 spec 4.3, plan 3.3).
// The screen turns each result into its message.

/// What the typed pages mean.
sealed class PageCheck {
  const PageCheck();
}

/// Both fields are fine. [end] is null when the stop option is off.
final class PagesOk extends PageCheck {
  const PagesOk(this.start, [this.end]);
  final int start;
  final int? end;

  @override
  bool operator ==(Object other) =>
      other is PagesOk && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'PagesOk($start, $end)';
}

/// A field is empty: the button is disabled, with no message (spec 5).
final class PagesEmpty extends PageCheck {
  const PagesEmpty();
}

/// The start page is not a whole number from 1 to [pageCount]:
/// "Enter a page from 1 to N".
final class StartInvalid extends PageCheck {
  const StartInvalid(this.pageCount);
  final int pageCount;
}

/// The end page is not a whole number from [start] to [pageCount]:
/// "Enter an end page from S to N".
final class EndInvalid extends PageCheck {
  const EndInvalid(this.start, this.pageCount);
  final int start;
  final int pageCount;
}

final _digits = RegExp(r'^[0-9]+$');

/// A whole number typed by the user, or null. Spaces around it are fine;
/// signs, decimals and letters are not.
int? wholeNumber(String text) {
  final t = text.trim();
  return _digits.hasMatch(t) ? int.tryParse(t) : null;
}

/// Checks the start page and, when the stop option is on, the [end] page,
/// against a document of [pageCount] pages. Never clamps (ST-01 6.2).
PageCheck checkPages(String start, String? end, int pageCount) {
  if (start.trim().isEmpty) return const PagesEmpty();
  final s = wholeNumber(start);
  if (s == null || s < 1 || s > pageCount) return StartInvalid(pageCount);
  if (end == null) return PagesOk(s);
  if (end.trim().isEmpty) return const PagesEmpty();
  final e = wholeNumber(end);
  if (e == null || e < s || e > pageCount) return EndInvalid(s, pageCount);
  return PagesOk(s, e);
}
