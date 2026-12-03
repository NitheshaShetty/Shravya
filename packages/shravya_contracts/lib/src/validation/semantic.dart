import '../models/manifest.dart';
import '../models/position.dart';
import '../models/scope.dart';
import '../models/text_chunk.dart';
import '../resolution/chunk_source.dart';
import 'contract_error.dart';

/// Checks the rules JSON Schema can't express, across a manifest and all of
/// its chunks (plan 3.4). Run [validateStructure] first: this assumes the
/// shapes are already valid.
///
/// If the page list itself is broken (gaps or wrong count), block and section
/// checks are skipped, because every later rule depends on page numbers.
List<ContractError> validateDocument(Manifest m, List<TextChunk> chunks) {
  final errors = <ContractError>[];
  void err(String code, String path, String message) =>
      errors.add(ContractError(code, path, message));

  // Pages run 1..N with no gaps.
  for (var i = 0; i < m.pages.length; i++) {
    if (m.pages[i].n != i + 1) {
      err(
        ErrorCodes.pageGap,
        'pages[$i].n',
        'Expected page ${i + 1} but found ${m.pages[i].n}. Pages must run 1 to N with no gaps.',
      );
      break;
    }
  }
  if (m.totals.pages != m.pages.length) {
    err(
      ErrorCodes.pageCountMismatch,
      'totals.pages',
      'totals.pages is ${m.totals.pages} but there are ${m.pages.length} pages.',
    );
  }
  if (errors.isNotEmpty) return errors;
  final n = m.pages.length;

  // Sections.
  final sectionIndex = <String, int>{};
  for (var i = 0; i < m.sections.length; i++) {
    sectionIndex[m.sections[i].id] = i;
  }
  if (m.hasSections != m.sections.isNotEmpty ||
      m.totals.sections != m.sections.length) {
    err(
      ErrorCodes.sectionHasSectionsMismatch,
      'hasSections',
      'hasSections is ${m.hasSections} and totals.sections is ${m.totals.sections}, but there are ${m.sections.length} sections.',
    );
  }
  for (var i = 0; i < m.sections.length; i++) {
    final s = m.sections[i];
    final parent = s.parent;
    if (parent == null) continue;
    final pi = sectionIndex[parent];
    if (pi == null || pi >= i) {
      err(
        ErrorCodes.sectionParentOrder,
        'sections[$i].parent',
        'Section ${s.id} has parent $parent, which must be listed before it.',
      );
    } else if (m.sections[pi].level >= s.level) {
      err(
        ErrorCodes.sectionParentLevel,
        'sections[$i].level',
        'Section ${s.id} is level ${s.level} but its parent $parent is level ${m.sections[pi].level}. A parent must have a lower level.',
      );
    }
  }

  // Chunks cover the pages in fixed runs of chunkPages.
  final expectedChunks = (n + m.chunkPages - 1) ~/ m.chunkPages;
  final byNumber = {for (final c in chunks) c.chunk: c};
  for (var c = 1; c <= expectedChunks; c++) {
    final chunk = byNumber[c];
    final first = (c - 1) * m.chunkPages + 1;
    final last = (c * m.chunkPages).clamp(1, n);
    if (chunk == null) {
      err(ErrorCodes.chunkPageRange, 'chunks[$c]', 'Chunk $c is missing.');
    } else if (chunk.firstPage != first || chunk.lastPage != last) {
      err(
        ErrorCodes.chunkPageRange,
        'chunks[$c]',
        'Chunk $c must cover pages $first to $last but covers ${chunk.firstPage} to ${chunk.lastPage}.',
      );
    }
  }
  for (final c in chunks) {
    if (c.chunk > expectedChunks) {
      err(
        ErrorCodes.chunkPageRange,
        'chunks[${c.chunk}]',
        'Chunk ${c.chunk} is beyond the last chunk ($expectedChunks).',
      );
    }
  }

  // Blocks.
  final perPage = List<int>.filled(n + 1, 0);
  final blocksById = <String, Block>{};
  var lastPage = 0;
  var lastIndex = 0;
  final ordered = [...chunks]..sort((a, b) => a.chunk.compareTo(b.chunk));
  for (final c in ordered) {
    for (var i = 0; i < c.blocks.length; i++) {
      final b = c.blocks[i];
      final path = 'chunks[${c.chunk}].blocks[$i]';
      blocksById[b.id] = b;
      if (b.page < 1 || b.page > n) {
        err(
          ErrorCodes.blockUnknownPage,
          '$path.page',
          'Block ${b.id} is on page ${b.page}, but the document has pages 1 to $n.',
        );
        continue;
      }
      if (b.page < c.firstPage || b.page > c.lastPage) {
        err(
          ErrorCodes.chunkPageRange,
          '$path.page',
          'Block ${b.id} is on page ${b.page}, outside chunk ${c.chunk} (pages ${c.firstPage} to ${c.lastPage}).',
        );
      }
      perPage[b.page]++;
      if (pageOfBlockId(b.id) != b.page) {
        err(
          ErrorCodes.blockIdPageMismatch,
          '$path.id',
          'Block ID ${b.id} does not match its page ${b.page}.',
        );
      }
      final idx = indexOfBlockId(b.id)!;
      final expectedIdx = b.page == lastPage ? lastIndex + 1 : 1;
      if (b.page < lastPage ||
          (pageOfBlockId(b.id) == b.page && idx != expectedIdx)) {
        err(
          ErrorCodes.blockOrder,
          '$path.id',
          'Block ${b.id} is out of reading order. Expected p${b.page}-b$expectedIdx.',
        );
      }
      lastPage = b.page;
      lastIndex = idx;
      final sec = b.section;
      if (sec != null && !sectionIndex.containsKey(sec)) {
        err(
          ErrorCodes.blockUnknownSection,
          '$path.section',
          'Block ${b.id} belongs to section $sec, which does not exist.',
        );
      }
    }
  }
  for (final p in m.pages) {
    if (perPage[p.n] != p.blockCount || (!p.hasText && p.blockCount > 0)) {
      err(
        ErrorCodes.blockCountMismatch,
        'pages[${p.n - 1}].blockCount',
        'Page ${p.n} declares ${p.blockCount} blocks (hasText: ${p.hasText}) but the chunks hold ${perPage[p.n]}.',
      );
    }
    if (p.content == PageContent.text && p.blockCount == 0) {
      err(
        ErrorCodes.pageContentMismatch,
        'pages[${p.n - 1}].content',
        'Page ${p.n} says it has text to read but holds no blocks.',
      );
    }
  }

  // Each block belongs to the deepest section that contains it (spec 4.3):
  // walking in reading order, the current section changes at each section's
  // start block. Blocks before the first section belong to none.
  final startsAt = {for (final s in m.sections) s.startBlock: s.id};
  String? current;
  for (final c in ordered) {
    for (var i = 0; i < c.blocks.length; i++) {
      final b = c.blocks[i];
      current = startsAt[b.id] ?? current;
      if (b.section != current &&
          (b.section == null || sectionIndex.containsKey(b.section))) {
        err(
          ErrorCodes.blockWrongSection,
          'chunks[${c.chunk}].blocks[$i].section',
          'Block ${b.id} is in section ${b.section ?? 'none'}, but by reading order it belongs to ${current ?? 'none'}.',
        );
      }
    }
  }

  // Section start blocks.
  for (var i = 0; i < m.sections.length; i++) {
    final s = m.sections[i];
    final start = blocksById[s.startBlock];
    if (start == null) {
      err(
        ErrorCodes.sectionStartBlockMissing,
        'sections[$i].startBlock',
        'Section ${s.id} starts at block ${s.startBlock}, which does not exist.',
      );
    } else if (start.page != s.startPage) {
      err(
        ErrorCodes.sectionStartPageMismatch,
        'sections[$i].startPage',
        'Section ${s.id} says it starts on page ${s.startPage}, but its start block ${s.startBlock} is on page ${start.page}.',
      );
    }
  }

  return errors;
}

/// Checks that [p] points at a real block and a valid offset in [m].
Future<List<ContractError>> validatePosition(
  Manifest m,
  ChunkSource text,
  Position p,
) async {
  final b = await text.block(p.block);
  if (b == null) {
    return [
      ContractError(
        ErrorCodes.positionUnknownBlock,
        'block',
        'Block ${p.block} does not exist in this document.',
      ),
    ];
  }
  if (p.offset > b.text.length) {
    return [
      ContractError(
        ErrorCodes.positionOffsetRange,
        'offset',
        'Offset ${p.offset} is past the end of block ${p.block} (length ${b.text.length}).',
      ),
    ];
  }
  return [
    if (!b.isSpoken)
      ContractError(
        ErrorCodes.positionExcludedBlock,
        'block',
        'Block ${p.block} is a ${b.role.name} block, which is not read aloud. A position must point at a spoken block.',
      ),
    // Page and section are copies of the block's; they can only be compared
    // when the position was taken against this same map.
    if (p.fingerprint == m.fingerprint &&
        (p.page != b.page || p.section != b.section))
      ContractError(
        ErrorCodes.positionPageSectionMismatch,
        'page',
        'Position says page ${p.page}, section ${p.section ?? 'none'}, but block ${p.block} is on page ${b.page}, section ${b.section ?? 'none'}.',
      ),
  ];
}

/// Checks that [s] refers to pages, sections and blocks that exist in [m].
/// Needs only the manifest: block IDs encode their page and index.
List<ContractError> validateScope(Manifest m, Scope s) {
  final n = m.pageCount;
  ContractError pageError(String path, int page) => ContractError(
    ErrorCodes.scopePageOutOfRange,
    path,
    'Page $page does not exist. Enter a page from 1 to $n.',
  );
  ContractError? checkSection(String path, String id) => m.section(id) == null
      ? ContractError(
          ErrorCodes.scopeUnknownSection,
          path,
          'Section $id does not exist.',
        )
      : null;

  switch (s) {
    case WholeScope():
      return const [];
    case StartFromScope(target: PageTarget(:final page)):
      return page < 1 || page > n ? [pageError('target.page', page)] : const [];
    case StartFromScope(target: SectionTarget(:final section)):
      return [?checkSection('target.section', section)];
    case StartFromScope(target: BlockTarget(:final block)):
      final page = pageOfBlockId(block);
      final idx = indexOfBlockId(block);
      final info = page == null ? null : m.page(page);
      if (info == null || idx == null || idx > info.blockCount) {
        return [
          ContractError(
            ErrorCodes.scopeUnknownBlock,
            'target.block',
            'Block $block does not exist in this document.',
          ),
        ];
      }
      return const [];
    case SectionOnlyScope(:final section):
      return [?checkSection('section', section)];
    case PageRangeScope(:final startPage, :final endPage):
      return [
        if (startPage < 1 || startPage > n) pageError('startPage', startPage),
        if (endPage < 1 || endPage > n) pageError('endPage', endPage),
        if (startPage > endPage)
          ContractError(
            ErrorCodes.scopeRangeReversed,
            'startPage',
            'The range starts on page $startPage, after it ends on page $endPage.',
          ),
      ];
  }
}
