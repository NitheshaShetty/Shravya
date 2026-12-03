// The quick checks done the moment a file is picked (spec 4.4, plan 4.2):
// the size, and what the file really is from its first bytes (ST-07).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

import 'import_limits.dart';
import 'import_message.dart';

/// The kinds of document the app reads.
enum DocType {
  pdf('pdf'),
  docx('docx'),
  txt('txt');

  const DocType(this.extension);
  final String extension;
}

@immutable
sealed class QuickCheckResult {
  const QuickCheckResult(this.sizeBytes);
  final int sizeBytes;
}

/// The file can be read as [type].
class QuickCheckOk extends QuickCheckResult {
  const QuickCheckOk(super.sizeBytes, this.type);
  final DocType type;
}

/// The file can't be used; [message] says why. [type] is set when the kind
/// is known (for the screen), else null.
class QuickCheckProblem extends QuickCheckResult {
  const QuickCheckProblem(super.sizeBytes, this.message, [this.type]);
  final ImportMessage message;
  final DocType? type;
}

/// Checks the file at [path]. Never throws: a file that can't be read gives
/// `import.cantOpen`.
QuickCheckResult quickCheck(
  String path, {
  int maxBytes = ImportLimits.maxBytes,
}) {
  final int size;
  final SniffedFormat sniffed;
  try {
    size = File(path).lengthSync();
    if (size == 0) return const QuickCheckProblem(0, ImportMessages.empty);
    sniffed = sniffFormat(path);
  } on FileSystemException {
    return const QuickCheckProblem(0, ImportMessages.cantOpen);
  }
  final type = switch (sniffed) {
    SniffedFormat.pdf => DocType.pdf,
    SniffedFormat.docx => DocType.docx,
    SniffedFormat.text => DocType.txt,
    _ => null,
  };
  if (size > maxBytes) {
    return QuickCheckProblem(size, ImportMessages.tooLarge, type);
  }
  return switch (sniffed) {
    SniffedFormat.ole => QuickCheckProblem(
      size,
      ImportMessages.oldOrLockedWord,
    ),
    SniffedFormat.image || SniffedFormat.zipOther => QuickCheckProblem(
      size,
      ImportMessages.notSupported,
    ),
    _ => QuickCheckOk(size, type!),
  };
}
