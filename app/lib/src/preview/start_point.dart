// "Start listening from here" (ST-10 spec 4.5): the start of a tapped
// paragraph. Since ST-11 it is kept as a scope (`startFrom` a block) in
// `scope.json`, like the other choices.
import 'package:shravya_contracts/shravya_contracts.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

/// The start of [block] in the document [map] describes.
Position positionAt(Manifest map, Block block, {DateTime? now}) => Position(
  documentId: map.documentId,
  fingerprint: map.fingerprint,
  block: block.id,
  offset: 0,
  page: block.page,
  section: block.section,
  updatedAt: manifestTimestamp(now ?? DateTime.now().toUtc()),
);

/// Whether [block] can be chosen as the start (only spoken text, 4.5).
bool canStartAt(Block block) => block.role == BlockRole.body;

/// The scope for "Start listening from here" on [block].
Scope scopeAt(Block block) => StartFromScope(BlockTarget(block.id));

/// [scopeAt] resolved, without reading text: the block is the start.
ResolvedScope resolvedAt(Manifest map, Block block, {DateTime? now}) =>
    ResolvedScope(
      start: positionAt(map, block, now: now),
      endBlock: null,
      skippedPages: const [],
      containingSection: block.section,
    );
