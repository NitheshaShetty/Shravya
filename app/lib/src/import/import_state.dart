// What the import flow shows (plan 4.3).
import 'package:flutter/foundation.dart';

import 'import_message.dart';
import 'quick_check.dart';

/// The file being imported.
@immutable
class ImportInfo {
  const ImportInfo({
    required this.name,
    required this.sizeBytes,
    this.type,
    this.id,
    this.pasted = false,
  });

  /// The name the phone gave, or the pasted text's title.
  final String name;
  final int sizeBytes;

  /// What the first bytes say, or null when unknown.
  final DocType? type;

  /// The import folder, or null when the file was refused before copying.
  final String? id;
  final bool pasted;
}

@immutable
sealed class ImportState {
  const ImportState();
}

/// Nothing picked: the Home card only.
class ImportIdle extends ImportState {
  const ImportIdle();
}

/// The picked file is being checked and copied.
class ImportCopying extends ImportState {
  const ImportCopying(this.name);
  final String name;
}

/// Checked: Continue, or [problem] and no Continue.
class ImportChecked extends ImportState {
  const ImportChecked(this.info, [this.problem]);
  final ImportInfo info;
  final ImportMessage? problem;
}

/// Reading; [page] of [pageCount] done (0 of 0 until the first page).
class ImportReading extends ImportState {
  const ImportReading(this.info, {this.page = 0, this.pageCount = 0});
  final ImportInfo info;
  final int page;
  final int pageCount;
}

/// Read. [note] is ST-07's line about skipped pages, or null.
class ImportReady extends ImportState {
  const ImportReady(
    this.info,
    this.pages,
    this.sections, [
    this.note,
    this.spokenWords = 0,
  ]);
  final ImportInfo info;
  final int pages;
  final int sections;
  final ImportMessage? note;

  /// Words that will be spoken, for the listening time (ST-10).
  final int spokenWords;
}

/// Can't be used: [message]. For a scanned document with some text,
/// [textPages] > 0 offers "Listen to the N pages with text".
class ImportProblem extends ImportState {
  const ImportProblem(
    this.info,
    this.message, {
    this.textPages = 0,
    this.sections = 0,
    this.spokenWords = 0,
  });
  final ImportInfo info;
  final ImportMessage message;
  final int textPages;

  /// Sections found, for Ready after "Listen to the N pages with text".
  final int sections;

  /// Spoken words, for Ready after "Listen to the N pages with text".
  final int spokenWords;

  /// Try again is offered: reading the kept copy again might work
  /// (ST-20 spec 4.4).
  bool get canTryAgain => info.id != null && isWorthRetrying(message);
}

/// Reading was cancelled (ST-20 spec 4.3). The copy is kept for Read again.
class ImportCancelled extends ImportState {
  const ImportCancelled(this.info);
  final ImportInfo info;
}

/// A failure that may not happen again: "Something went wrong" and "Not
/// enough space" (ST-20 spec 4.4.1). Locked, damaged, scanned, empty and
/// too large files would fail the same way.
bool isWorthRetrying(ImportMessage message) =>
    message.key == ImportMessages.internalKey ||
    message.key == ImportMessages.noSpace.key;
