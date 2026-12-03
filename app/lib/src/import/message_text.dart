// The words for an [ImportMessage], from the string file (plan 4.4). The
// only place screens turn a message key into text.
import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import 'import_message.dart';

/// A message's title, what happened, and what to do (or null).
@immutable
class MessageText {
  const MessageText(this.title, this.what, [this.todo]);

  final String title;
  final String what;
  final String? todo;

  /// What happened and what to do, as one paragraph.
  String get body => todo == null ? what : '$what $todo';

  @override
  bool operator ==(Object other) =>
      other is MessageText &&
      other.title == title &&
      other.what == what &&
      other.todo == todo;

  @override
  int get hashCode => Object.hash(title, what, todo);

  @override
  String toString() => '$title. $body';
}

/// The text for [m]. An unknown key gets the "Something went wrong" message,
/// so the user is never left without one (as ST-07 does).
MessageText messageText(AppLocalizations l, ImportMessage m) => switch (m.key) {
  'error.pdf.encrypted' => MessageText(
    l.errorPdfEncryptedTitle,
    l.errorPdfEncryptedWhat,
    l.errorPdfEncryptedTodo,
  ),
  'error.docx.encrypted' => MessageText(
    l.errorDocxEncryptedTitle,
    l.errorDocxEncryptedWhat,
    l.errorDocxEncryptedTodo,
  ),
  'error.pdf.corrupted' => MessageText(
    l.errorPdfCorruptedTitle,
    l.errorPdfCorruptedWhat,
    l.errorPdfCorruptedTodo,
  ),
  'error.docx.corrupted' => MessageText(
    l.errorDocxCorruptedTitle,
    l.errorDocxCorruptedWhat,
    l.errorDocxCorruptedTodo,
  ),
  'error.pdf.tooLarge' => MessageText(
    l.errorPdfTooLargeTitle,
    l.errorPdfTooLargeWhat,
  ),
  'error.docx.tooLarge' => MessageText(
    l.errorDocxTooLargeTitle,
    l.errorDocxTooLargeWhat,
  ),
  'error.txt.tooLarge' => MessageText(
    l.errorTxtTooLargeTitle,
    l.errorTxtTooLargeWhat,
  ),
  'error.pdf.unsupported' => MessageText(
    l.errorPdfUnsupportedTitle,
    l.errorPdfUnsupportedWhat,
    l.errorPdfUnsupportedTodo,
  ),
  'error.docx.unsupported' => MessageText(
    l.errorDocxUnsupportedTitle,
    l.errorDocxUnsupportedWhat,
    l.errorDocxUnsupportedTodo,
  ),
  'error.docx.legacyDoc' => MessageText(
    l.errorDocxLegacyDocTitle,
    l.errorDocxLegacyDocWhat,
    l.errorDocxLegacyDocTodo,
  ),
  'error.txt.unsupported' => MessageText(
    l.errorTxtUnsupportedTitle,
    l.errorTxtUnsupportedWhat,
  ),
  'error.txt.encoding' => MessageText(
    l.errorTxtEncodingTitle,
    l.errorTxtEncodingWhat,
    l.errorTxtEncodingTodo,
  ),
  'error.extract.internal' => MessageText(
    l.errorExtractInternalTitle,
    l.errorExtractInternalWhat,
    l.errorExtractInternalTodo,
  ),
  'verdict.empty' => MessageText(l.verdictEmptyTitle, l.verdictEmptyWhat),
  'verdict.unreadableText' => MessageText(
    l.verdictUnreadableTextTitle,
    l.verdictUnreadableTextWhat,
    l.verdictUnreadableTextTodo,
  ),
  'import.notSupported' => MessageText(
    l.importNotSupportedTitle,
    l.importNotSupportedWhat,
  ),
  'import.cantOpen' => MessageText(
    l.importCantOpenTitle,
    l.importCantOpenWhat,
    l.importCantOpenTodo,
  ),
  'import.noSpace' => MessageText(
    l.importNoSpaceTitle,
    l.importNoSpaceWhat,
    l.importNoSpaceTodo,
  ),
  'import.oldOrLockedWord' => MessageText(
    l.importOldOrLockedWordTitle,
    l.importOldOrLockedWordWhat,
    l.importOldOrLockedWordTodo,
  ),
  'verdict.scanned' => MessageText(
    l.verdictScannedTitle,
    l.verdictScannedWhat,
    m.count > 0 ? l.verdictScannedTodo(m.count) : null,
  ),
  'verdict.readable.picturePages' => MessageText(
    l.verdictReadablePicturePagesTitle,
    _pageList(l, m.pages),
    l.verdictReadablePicturePagesTodo(m.pages.length),
  ),
  _ => messageText(l, const ImportMessage(ImportMessages.internalKey)),
};

/// "Page 4 has…", "Pages 4 and 9 have…", "Pages 4, 9 and 12 have…",
/// "Pages 4, 9, 12 and 7 more have…" (ST-07).
String _pageList(AppLocalizations l, List<int> p) => switch (p.length) {
  1 => l.verdictReadablePicturePagesWhatOne(p[0]),
  2 => l.verdictReadablePicturePagesWhatTwo(p[0], p[1]),
  3 => l.verdictReadablePicturePagesWhatThree(p[0], p[1], p[2]),
  _ => l.verdictReadablePicturePagesWhatMore(p[0], p[1], p[2], p.length - 3),
};
