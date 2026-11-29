import 'package:meta/meta.dart';

/// What part of a document to play (spec 6.1).
@immutable
sealed class Scope {
  const Scope({this.schemaVersion = '1.0'});

  factory Scope.fromJson(Map<String, dynamic> json) {
    final v = json['schemaVersion'] as String? ?? '1.0';
    return switch (json['kind']) {
      'whole' => WholeScope(schemaVersion: v),
      'startFrom' => StartFromScope(
        ScopeTarget.fromJson(json['target'] as Map<String, dynamic>),
        schemaVersion: v,
      ),
      'sectionOnly' => SectionOnlyScope(
        json['section'] as String,
        schemaVersion: v,
      ),
      'pageRange' => PageRangeScope(
        json['startPage'] as int,
        json['endPage'] as int,
        schemaVersion: v,
      ),
      final k => throw FormatException('Unknown scope kind: $k'),
    };
  }

  final String schemaVersion;

  Map<String, dynamic> toJson();
}

/// The whole document, from the saved position or the start.
final class WholeScope extends Scope {
  const WholeScope({super.schemaVersion});

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': 'whole',
  };
}

/// From a target to the end of the document.
final class StartFromScope extends Scope {
  const StartFromScope(this.target, {super.schemaVersion});

  final ScopeTarget target;

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': 'startFrom',
    'target': target.toJson(),
  };
}

/// One section including its sub-sections, then stop.
final class SectionOnlyScope extends Scope {
  const SectionOnlyScope(this.section, {super.schemaVersion});

  final String section;

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': 'sectionOnly',
    'section': section,
  };
}

/// Pages [startPage] to [endPage] inclusive, then stop.
final class PageRangeScope extends Scope {
  const PageRangeScope(this.startPage, this.endPage, {super.schemaVersion});

  final int startPage;
  final int endPage;

  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': 'pageRange',
    'startPage': startPage,
    'endPage': endPage,
  };
}

/// Where a [StartFromScope] begins.
@immutable
sealed class ScopeTarget {
  const ScopeTarget();

  factory ScopeTarget.fromJson(Map<String, dynamic> json) =>
      switch (json['type']) {
        'page' => PageTarget(json['page'] as int),
        'section' => SectionTarget(json['section'] as String),
        'block' => BlockTarget(json['block'] as String),
        final t => throw FormatException('Unknown scope target type: $t'),
      };

  Map<String, dynamic> toJson();
}

final class PageTarget extends ScopeTarget {
  const PageTarget(this.page);
  final int page;

  @override
  Map<String, dynamic> toJson() => {'type': 'page', 'page': page};
}

final class SectionTarget extends ScopeTarget {
  const SectionTarget(this.section);
  final String section;

  @override
  Map<String, dynamic> toJson() => {'type': 'section', 'section': section};
}

/// From "Start listening from here" on a tapped paragraph.
final class BlockTarget extends ScopeTarget {
  const BlockTarget(this.block);
  final String block;

  @override
  Map<String, dynamic> toJson() => {'type': 'block', 'block': block};
}
