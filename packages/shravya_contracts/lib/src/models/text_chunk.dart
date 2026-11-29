import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'text_chunk.g.dart';

enum BlockKind { heading, paragraph, listItem, tableRow, caption }

/// Every role except [body] is excluded from speech by default (spec 4.3).
enum BlockRole { body, header, footer, pageNumber, reference }

/// Blocks for pages [firstPage] to [lastPage] (plan 3.1).
@immutable
@JsonSerializable(explicitToJson: true)
class TextChunk {
  const TextChunk({
    required this.schemaVersion,
    required this.documentId,
    required this.chunk,
    required this.firstPage,
    required this.lastPage,
    required this.blocks,
  });

  factory TextChunk.fromJson(Map<String, dynamic> json) =>
      _$TextChunkFromJson(json);

  final String schemaVersion;
  final String documentId;
  final int chunk;
  final int firstPage;
  final int lastPage;
  final List<Block> blocks;

  Map<String, dynamic> toJson() => _$TextChunkToJson(this);
}

/// One block of text on exactly one page (spec 4.3).
@immutable
@JsonSerializable()
class Block {
  const Block({
    required this.id,
    required this.kind,
    required this.text,
    required this.page,
    required this.section,
    required this.role,
    required this.continues,
  });

  factory Block.fromJson(Map<String, dynamic> json) => _$BlockFromJson(json);

  final String id;
  final BlockKind kind;
  final String text;
  final int page;
  final String? section;
  final BlockRole role;

  /// First half of a paragraph split at a page boundary.
  final bool continues;

  /// Whether this block is read aloud by default.
  bool get isSpoken => role == BlockRole.body;

  Map<String, dynamic> toJson() => _$BlockToJson(this);
}

final _blockIdPattern = RegExp(r'^p(\d+)-b(\d+)$');

/// The page encoded in a block ID such as `p42-b3`, or null if malformed.
int? pageOfBlockId(String id) {
  final m = _blockIdPattern.firstMatch(id);
  return m == null ? null : int.parse(m.group(1)!);
}

/// The 1-based index encoded in a block ID such as `p42-b3`, or null.
int? indexOfBlockId(String id) {
  final m = _blockIdPattern.firstMatch(id);
  return m == null ? null : int.parse(m.group(2)!);
}
