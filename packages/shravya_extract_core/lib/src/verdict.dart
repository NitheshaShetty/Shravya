// The one-word result of checking a finished extraction (ST-07 spec 4.1,
// plan 4.4): readable, empty, scanned or unreadable text, and the pages with
// nothing to read.
import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import 'extractor.dart';

/// What a finished extraction is, for the user.
enum VerdictKind {
  /// Has readable text; play it.
  readable,

  /// No readable text and no pictures.
  empty,

  /// Mostly pictures of pages (or only pictures): reading text from
  /// pictures is not supported yet.
  scanned,

  /// PDF whose characters mostly have no letter mapping: the words would
  /// come out broken.
  unreadableText,
}

/// The verdict with the facts the app needs to explain it.
@immutable
class ExtractionVerdict {
  const ExtractionVerdict(
    this.kind, {
    this.pictureOnlyPages = const [],
    this.blankPages = const [],
    this.textPages = 0,
  });

  final VerdictKind kind;

  /// Pages (1-based) with no readable text but a picture, and with neither.
  /// The app tells the user it skips picture-only pages; blank pages are
  /// skipped without a word.
  final List<int> pictureOnlyPages;
  final List<int> blankPages;

  /// Pages with readable text. For [VerdictKind.scanned], the app offers to
  /// play these when there are any (spec Q1).
  final int textPages;

  @override
  String toString() =>
      '${kind.name} (text pages $textPages, picture-only '
      '${pictureOnlyPages.length}, blank ${blankPages.length})';
}

/// Share of pages without readable text from which a PDF counts as scanned.
const scannedPageShare = 0.8;

/// DOCX with pictures and fewer readable words than this counts as scanned.
const scannedDocxWords = 20;

/// Share of characters without a letter mapping above which a PDF's text is
/// unreadable (spec Q5), and the least count for the rule to apply.
const unreadableShare = 0.2;
const unreadableMinChars = 50;

/// The verdict for [m] and [r] (ST-07 spec 4.1). The first rule that matches
/// wins:
///
/// 1. PDF with more than 20% of its characters unmapped (and at least 50):
///    `unreadableText`. First, because dropped characters leave pages
///    looking empty.
/// 2. No readable words: `scanned` if there are pictures, else `empty`.
/// 3. PDF with at least 80% of pages without readable text, mostly
///    picture-only rather than blank; or DOCX with pictures and fewer than
///    20 readable words: `scanned`.
/// 4. Otherwise `readable`.
ExtractionVerdict assess(Manifest m, ExtractionReport r) {
  final pictureOnly = <int>[];
  final blank = <int>[];
  var text = 0;
  for (final p in m.pages) {
    switch (_content(p)) {
      case PageContent.text:
        text++;
      case PageContent.pictureOnly:
        pictureOnly.add(p.n);
      case PageContent.blank:
        blank.add(p.n);
    }
  }
  ExtractionVerdict v(VerdictKind k) => ExtractionVerdict(
    k,
    pictureOnlyPages: pictureOnly,
    blankPages: blank,
    textPages: text,
  );

  final format = m.source.format;
  final unmapped = r.unmappedChars;
  if (format == SourceFormat.pdf &&
      unmapped >= unreadableMinChars &&
      unmapped > unreadableShare * (unmapped + r.readableChars)) {
    return v(VerdictKind.unreadableText);
  }
  final hasPictures = pictureOnly.isNotEmpty || r.pictures > 0;
  if (r.readableWords == 0) {
    return v(hasPictures ? VerdictKind.scanned : VerdictKind.empty);
  }
  final n = m.pages.length;
  final without = pictureOnly.length + blank.length;
  if (format == SourceFormat.pdf &&
      without >= scannedPageShare * n &&
      pictureOnly.length >= blank.length) {
    return v(VerdictKind.scanned);
  }
  if (format == SourceFormat.docx &&
      r.pictures > 0 &&
      r.readableWords < scannedDocxWords) {
    return v(VerdictKind.scanned);
  }
  return v(VerdictKind.readable);
}

/// A 1.0 page has no `content`: any block counts as text.
PageContent _content(PageInfo p) =>
    p.content ?? (p.hasText ? PageContent.text : PageContent.blank);
