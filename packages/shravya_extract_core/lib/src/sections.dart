// Sections as chunks are sent (ST-05 plan 4.1). Extractors mark the blocks
// that start a section; the tracker turns marks into ST-01 sections in
// document order and gives every block the deepest open section. Nothing
// already sent ever changes (ST-05 spec Q1).
import 'package:meta/meta.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

/// The mark an extractor puts on a block that starts a section.
@immutable
class SectionStart {
  const SectionStart(this.title, this.level, {this.exactLevel = false})
    : assert(level >= 1 && level <= 3);

  /// The heading's text, normalised.
  final String title;

  /// 1 to 3 (ST-01 4.4). The tracker may make it shallower when a level
  /// is skipped (see [SectionTracker]), unless [exactLevel] is set.
  final int level;

  /// Keep [level] as it is: a PDF outline entry's level is its depth (ST-05
  /// spec 4.2), even when reading order puts it before its parent.
  final bool exactLevel;
}

/// How a document's sections were found (ST-05 plan 4.7).
enum SectionSource {
  /// The PDF's own outline (bookmarks).
  outline,

  /// PDF heading detection from font size, weight and numbering.
  detected,

  /// DOCX Heading 1 to 3 styles.
  styles,

  /// TXT chapter lines.
  chapterLines,

  /// No sections found: `hasSections: false`.
  none,
}

/// Longest section title kept (ST-05 spec 4.1).
const maxSectionTitle = 120;

/// Builds the section list as blocks are sent, in order.
class SectionTracker {
  /// Sections opened so far, in document order.
  final List<Section> sections = [];

  /// The open sections, outermost first.
  final List<Section> _open = [];

  /// Called for each block as it is sent. Opens a section when [mark] is
  /// set, and returns the block's section: the deepest open one, or null
  /// before the first section.
  ///
  /// A section is never more than one level below its parent: a level-3
  /// mark under a level-1 section becomes level 2 (ST-05 spec 4.3, 4.4).
  String? onBlock(String blockId, int page, SectionStart? mark) {
    final title = mark == null ? '' : cutTitle(mark.title);
    if (mark != null && title.isNotEmpty) {
      while (_open.isNotEmpty && _open.last.level >= mark.level) {
        _open.removeLast();
      }
      final parent = _open.isEmpty ? null : _open.last;
      final level = !mark.exactLevel && mark.level > (parent?.level ?? 0) + 1
          ? (parent?.level ?? 0) + 1
          : mark.level;
      final s = Section(
        id: 's${sections.length + 1}',
        title: title,
        level: level,
        parent: parent?.id,
        startBlock: blockId,
        startPage: page,
      );
      sections.add(s);
      _open.add(s);
    }
    return _open.isEmpty ? null : _open.last.id;
  }

  /// A references section is open: the deepest open section or one of its
  /// parents is titled References, Bibliography, Works Cited or Literature
  /// Cited (ST-06 spec 4.5).
  bool get inReferences => _open.any((s) => isReferencesTitle(s.title));
}

final _referencesTitle = RegExp(
  r'^(references|bibliography|works cited|literature cited)$',
  caseSensitive: false,
);

/// A references heading, with any section numbering ("7 References",
/// "Appendix: Bibliography" is not one).
bool isReferencesTitle(String title) => _referencesTitle.hasMatch(
  title.trim().replaceFirst(RegExp(r'^[\dIVXivx.)\s]+(?=[A-Za-z])'), ''),
);

/// [title] with whitespace collapsed, cut at [maxSectionTitle] characters on
/// a word boundary, ending with "…" when cut.
String cutTitle(String title) {
  final t = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length <= maxSectionTitle) return t;
  final room = t.substring(0, maxSectionTitle - 1);
  final space = room.lastIndexOf(' ');
  return '${(space > 0 ? room.substring(0, space) : room).trimRight()}…';
}
