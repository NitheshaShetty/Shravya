// What the user is told when a file can't be used, or has nothing to read
// (ST-07 spec 4.3, plan 4.5). English for now; every message has a stable
// key so translations can be added later (spec Q4).
import 'package:meta/meta.dart';

import 'extractor.dart';
import 'verdict.dart';

/// One message for the user.
@immutable
class UserMessage {
  const UserMessage(this.key, this.title, this.what, [this.todo]);

  /// Stable key, for translations: `error.<code>` or `verdict.<kind>`.
  final String key;

  /// A few words.
  final String title;

  /// What happened, in one plain sentence.
  final String what;

  /// What the user can do, in one plain sentence, or null.
  final String? todo;

  @override
  String toString() => '$title. $what${todo == null ? '' : ' $todo'}';
}

const _protected = (
  'Protected file',
  'This file is locked with a password.',
  'Open it in another app, remove the password, and try again.',
);
const _damaged = (
  "Can't open this file",
  'This file seems damaged or incomplete.',
  'Try downloading it again, or open it in another app and save a new copy.',
);
const _tooLarge = (
  'File too large',
  'This file is too large. The limit is 50 MB and 2,000 pages.',
  null,
);

UserMessage _m(String code, (String, String, String?) t) =>
    UserMessage('error.$code', t.$1, t.$2, t.$3);

final Map<String, UserMessage> _errors = {
  ExtractionErrors.encrypted: _m(ExtractionErrors.encrypted, _protected),
  ExtractionErrors.docxEncrypted: _m(
    ExtractionErrors.docxEncrypted,
    _protected,
  ),
  ExtractionErrors.corrupted: _m(ExtractionErrors.corrupted, _damaged),
  ExtractionErrors.docxCorrupted: _m(ExtractionErrors.docxCorrupted, _damaged),
  ExtractionErrors.tooLarge: _m(ExtractionErrors.tooLarge, _tooLarge),
  ExtractionErrors.docxTooLarge: _m(ExtractionErrors.docxTooLarge, _tooLarge),
  ExtractionErrors.txtTooLarge: _m(ExtractionErrors.txtTooLarge, _tooLarge),
  ExtractionErrors.unsupported: _m(ExtractionErrors.unsupported, (
    "Can't read this PDF",
    "This kind of PDF isn't supported yet.",
    'If you can, save it again as a normal PDF.',
  )),
  ExtractionErrors.docxUnsupported: _m(ExtractionErrors.docxUnsupported, (
    "Can't read this Word file",
    "This kind of Word file isn't supported yet.",
    'Open it in Word or Google Docs and save it again as .docx.',
  )),
  ExtractionErrors.docxLegacyDoc: _m(ExtractionErrors.docxLegacyDoc, (
    'Old Word format',
    'This is an older Word file (.doc).',
    'Open it in Word or Google Docs and save it as .docx.',
  )),
  ExtractionErrors.txtUnsupported: _m(ExtractionErrors.txtUnsupported, (
    'Not a text file',
    "This file doesn't contain plain text.",
    null,
  )),
  ExtractionErrors.txtEncoding: _m(ExtractionErrors.txtEncoding, (
    "Can't read the characters",
    "The characters in this file couldn't be read.",
    'Save it again as UTF-8 text.',
  )),
  ExtractionErrors.internal: _m(ExtractionErrors.internal, (
    'Something went wrong',
    "The app couldn't read this file.",
    'Please try again. If it keeps happening, report it.',
  )),
};

/// The message for an error [code], or null for `extract.cancelled` (the
/// user stopped it; nothing to say). An unknown code gets the internal
/// fault message, so the user is never left without one.
UserMessage? messageFor(String code) {
  if (code == ExtractionErrors.cancelled) return null;
  return _errors[code] ?? _errors[ExtractionErrors.internal];
}

/// The message for a [verdict], or null when it is `readable` with every
/// page readable. For `readable` with picture-only pages, the message lists
/// them; blank pages are skipped without a word.
UserMessage? messageForVerdict(ExtractionVerdict verdict) =>
    switch (verdict.kind) {
      VerdictKind.empty => const UserMessage(
        'verdict.empty',
        'Nothing to read',
        'This document has no text.',
      ),
      VerdictKind.scanned => UserMessage(
        'verdict.scanned',
        'Scanned document',
        'This looks like a scanned document or pictures of pages. '
            "Reading text from pictures isn't supported yet.",
        verdict.textPages > 0
            ? 'You can listen to the ${_pages(verdict.textPages)} '
                  'that have text.'
            : null,
      ),
      VerdictKind.unreadableText => const UserMessage(
        'verdict.unreadableText',
        "Can't read the text",
        "The text in this PDF is stored in a way that can't be read.",
        'Try another copy of the document.',
      ),
      VerdictKind.readable =>
        verdict.pictureOnlyPages.isEmpty
            ? null
            : UserMessage(
                'verdict.readable.picturePages',
                'Some pages are pictures',
                '${_pageList(verdict.pictureOnlyPages)} '
                    '${verdict.pictureOnlyPages.length == 1 ? 'has' : 'have'}'
                    ' no text to read.',
                verdict.pictureOnlyPages.length == 1
                    ? 'It will be skipped.'
                    : 'They will be skipped.',
              ),
    };

String _pages(int n) => n == 1 ? '1 page' : '$n pages';

/// "Page 4", "Pages 4 and 9", "Pages 4, 9 and 12", "Pages 4, 9, 12 and 7
/// more".
String _pageList(List<int> pages) {
  if (pages.length == 1) return 'Page ${pages.single}';
  const shown = 3;
  if (pages.length <= shown) {
    return 'Pages ${pages.sublist(0, pages.length - 1).join(', ')} and '
        '${pages.last}';
  }
  return 'Pages ${pages.take(shown).join(', ')} and '
      '${pages.length - shown} more';
}
