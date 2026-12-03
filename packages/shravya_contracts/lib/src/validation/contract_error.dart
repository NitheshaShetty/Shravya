import 'package:meta/meta.dart';

/// One validation failure.
///
/// [code] is stable and is what tests and callers match on, for example
/// `page.gap` or `scope.rangeReversed`. [message] is for people and may change.
@immutable
class ContractError {
  const ContractError(this.code, this.path, this.message);

  /// Stable error code.
  final String code;

  /// Where the problem is, for example `pages[3].n` or `blocks[12].section`.
  final String path;

  /// Human-readable explanation.
  final String message;

  @override
  String toString() => '$code at ${path.isEmpty ? '(root)' : path}: $message';

  @override
  bool operator ==(Object other) =>
      other is ContractError &&
      other.code == code &&
      other.path == path &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, path, message);
}

/// All error codes the validators can produce.
abstract final class ErrorCodes {
  // Structural.
  static const schemaInvalid = 'schema.invalid';
  static const versionUnsupportedMajor = 'version.unsupportedMajor';

  // Pages.
  static const pageGap = 'page.gap';
  static const pageCountMismatch = 'page.countMismatch';
  static const pageContentMismatch = 'page.contentMismatch';

  // Blocks.
  static const blockUnknownPage = 'block.unknownPage';
  static const blockIdPageMismatch = 'block.idPageMismatch';
  static const blockUnknownSection = 'block.unknownSection';
  static const blockOrder = 'block.order';
  static const blockCountMismatch = 'block.countMismatch';
  static const blockWrongSection = 'block.wrongSection';

  // Sections.
  static const sectionStartBlockMissing = 'section.startBlockMissing';
  static const sectionStartPageMismatch = 'section.startPageMismatch';
  static const sectionParentOrder = 'section.parentOrder';
  static const sectionParentLevel = 'section.parentLevel';
  static const sectionHasSectionsMismatch = 'section.hasSectionsMismatch';

  // Chunks.
  static const chunkPageRange = 'chunk.pageRange';

  // Positions.
  static const positionUnknownBlock = 'position.unknownBlock';
  static const positionOffsetRange = 'position.offsetRange';
  static const positionExcludedBlock = 'position.excludedBlock';
  static const positionPageSectionMismatch = 'position.pageSectionMismatch';

  // Scopes.
  static const scopePageOutOfRange = 'scope.pageOutOfRange';
  static const scopeRangeReversed = 'scope.rangeReversed';
  static const scopeUnknownSection = 'scope.unknownSection';
  static const scopeUnknownBlock = 'scope.unknownBlock';

  /// Every semantic code. Tests check each one has an invalid example.
  static const semantic = [
    pageGap,
    pageCountMismatch,
    pageContentMismatch,
    blockUnknownPage,
    blockIdPageMismatch,
    blockUnknownSection,
    blockOrder,
    blockCountMismatch,
    blockWrongSection,
    sectionStartBlockMissing,
    sectionStartPageMismatch,
    sectionParentOrder,
    sectionParentLevel,
    sectionHasSectionsMismatch,
    chunkPageRange,
    positionUnknownBlock,
    positionOffsetRange,
    positionExcludedBlock,
    positionPageSectionMismatch,
    scopePageOutOfRange,
    scopeRangeReversed,
    scopeUnknownSection,
    scopeUnknownBlock,
  ];
}
