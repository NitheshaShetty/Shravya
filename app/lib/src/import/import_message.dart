// A message for the user, named by its key, with the values some messages
// need. Keys are ST-07's (`error.<code>`, `verdict.<kind>`) plus this
// story's `import.*` (spec 7). The words live in the string file.
import 'package:flutter/foundation.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

@immutable
class ImportMessage {
  const ImportMessage(this.key, {this.count = 0, this.pages = const []});

  /// From an extractor error code (ST-07 `messageFor`).
  factory ImportMessage.error(String code) =>
      ImportMessage(messageFor(code)?.key ?? ImportMessages.internalKey);

  /// From a verdict, or null when there is nothing to say.
  static ImportMessage? verdict(ExtractionVerdict v) {
    final m = messageForVerdict(v);
    if (m == null) return null;
    return ImportMessage(m.key, count: v.textPages, pages: v.pictureOnlyPages);
  }

  final String key;

  /// Pages with text, for `verdict.scanned`.
  final int count;

  /// Picture-only pages, for `verdict.readable.picturePages`.
  final List<int> pages;

  @override
  bool operator ==(Object other) =>
      other is ImportMessage &&
      other.key == key &&
      other.count == count &&
      listEquals(other.pages, pages);

  @override
  int get hashCode => Object.hash(key, count, Object.hashAll(pages));

  @override
  String toString() => 'ImportMessage($key, $count, $pages)';
}

/// The keys this story adds (spec 7, Q3), and the ST-07 ones it uses by name.
abstract final class ImportMessages {
  static const notSupported = ImportMessage('import.notSupported');
  static const cantOpen = ImportMessage('import.cantOpen');
  static const noSpace = ImportMessage('import.noSpace');
  static const oldOrLockedWord = ImportMessage('import.oldOrLockedWord');
  static const empty = ImportMessage('verdict.empty');
  static const tooLarge = ImportMessage('error.pdf.tooLarge');
  static const internalKey = 'error.extract.internal';
}

/// Something went wrong that the user should be told about.
class ImportFailure implements Exception {
  const ImportFailure(this.message);
  final ImportMessage message;

  @override
  String toString() => 'ImportFailure(${message.key})';
}
