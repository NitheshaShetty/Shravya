import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'manifest.g.dart';

/// Source file format.
enum SourceFormat { pdf, docx, txt, pasted }

/// How page numbers were obtained (spec 4.1, PRD 8.7.1 Page definition).
enum PageKind { pdf, approximate, virtual }

/// What a page holds for the listener (since 1.1, ST-07 spec 4.2).
enum PageContent { text, pictureOnly, blank }

/// Document info, pages and sections. Holds no block text (spec 4.1).
@immutable
@JsonSerializable(explicitToJson: true)
class Manifest {
  const Manifest({
    required this.schemaVersion,
    required this.documentId,
    required this.fingerprint,
    required this.source,
    required this.title,
    required this.language,
    required this.extractor,
    required this.createdAt,
    required this.pageKind,
    required this.chunkPages,
    required this.totals,
    required this.hasSections,
    required this.pages,
    required this.sections,
  });

  factory Manifest.fromJson(Map<String, dynamic> json) =>
      _$ManifestFromJson(json);

  final String schemaVersion;
  final String documentId;
  final String fingerprint;
  final SourceInfo source;
  final String title;
  final String language;
  final ExtractorInfo extractor;
  final String createdAt;
  final PageKind pageKind;

  /// Pages per text chunk.
  final int chunkPages;
  final Totals totals;
  final bool hasSections;
  final List<PageInfo> pages;
  final List<Section> sections;

  /// Number of pages (N).
  int get pageCount => pages.length;

  /// Chunk number (1-based) that holds [page].
  int chunkForPage(int page) => (page + chunkPages - 1) ~/ chunkPages;

  /// The page entry for [page], or null if out of range.
  PageInfo? page(int page) =>
      page >= 1 && page <= pages.length ? pages[page - 1] : null;

  /// The section with [id], or null.
  Section? section(String id) {
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  Map<String, dynamic> toJson() => _$ManifestToJson(this);
}

@immutable
@JsonSerializable()
class SourceInfo {
  const SourceInfo({
    required this.fileName,
    required this.format,
    required this.sizeBytes,
  });

  factory SourceInfo.fromJson(Map<String, dynamic> json) =>
      _$SourceInfoFromJson(json);

  final String fileName;
  final SourceFormat format;
  final int sizeBytes;

  Map<String, dynamic> toJson() => _$SourceInfoToJson(this);
}

@immutable
@JsonSerializable()
class ExtractorInfo {
  const ExtractorInfo({required this.name, required this.version});

  factory ExtractorInfo.fromJson(Map<String, dynamic> json) =>
      _$ExtractorInfoFromJson(json);

  final String name;
  final String version;

  Map<String, dynamic> toJson() => _$ExtractorInfoToJson(this);
}

@immutable
@JsonSerializable()
class Totals {
  const Totals({
    required this.pages,
    required this.sections,
    required this.words,
  });

  factory Totals.fromJson(Map<String, dynamic> json) => _$TotalsFromJson(json);

  final int pages;
  final int sections;
  final int words;

  Map<String, dynamic> toJson() => _$TotalsToJson(this);
}

/// One page (spec 4.2).
@immutable
@JsonSerializable()
class PageInfo {
  const PageInfo({
    required this.n,
    required this.label,
    required this.hasText,
    required this.blockCount,
    this.content,
  });

  factory PageInfo.fromJson(Map<String, dynamic> json) =>
      _$PageInfoFromJson(json);

  /// 1-based page number.
  final int n;

  /// Printed page label, where known.
  final String? label;

  /// True when the page has any block at all, even only a page number.
  final bool hasText;
  final int blockCount;

  /// Text, picture only or blank (since 1.1). Null in 1.0 maps. Players
  /// should use this, when present, to skip pages with nothing to read.
  @JsonKey(includeIfNull: false)
  final PageContent? content;

  Map<String, dynamic> toJson() => _$PageInfoToJson(this);
}

/// One section (spec 4.4). End points are derived, never stored.
@immutable
@JsonSerializable()
class Section {
  const Section({
    required this.id,
    required this.title,
    required this.level,
    required this.parent,
    required this.startBlock,
    required this.startPage,
  });

  factory Section.fromJson(Map<String, dynamic> json) =>
      _$SectionFromJson(json);

  final String id;
  final String title;

  /// 1 to 3.
  final int level;
  final String? parent;
  final String startBlock;
  final int startPage;

  Map<String, dynamic> toJson() => _$SectionToJson(this);
}
