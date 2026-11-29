import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'position.g.dart';

/// One point in a document (spec 5).
@immutable
@JsonSerializable()
class Position {
  const Position({
    this.schemaVersion = '1.0',
    required this.documentId,
    required this.fingerprint,
    required this.block,
    required this.offset,
    required this.page,
    required this.section,
    this.timeOffsetMs,
    required this.updatedAt,
  });

  factory Position.fromJson(Map<String, dynamic> json) =>
      _$PositionFromJson(json);

  final String schemaVersion;
  final String documentId;
  final String fingerprint;
  final String block;

  /// UTF-16 code units into the block's text.
  final int offset;
  final int page;
  final String? section;

  /// Milliseconds into stored audio, when it exists (Phase 3).
  final int? timeOffsetMs;
  final String updatedAt;

  Map<String, dynamic> toJson() => _$PositionToJson(this);

  @override
  bool operator ==(Object other) =>
      other is Position &&
      other.documentId == documentId &&
      other.fingerprint == fingerprint &&
      other.block == block &&
      other.offset == offset &&
      other.page == page &&
      other.section == section &&
      other.timeOffsetMs == timeOffsetMs;

  @override
  int get hashCode => Object.hash(
    documentId,
    fingerprint,
    block,
    offset,
    page,
    section,
    timeOffsetMs,
  );

  @override
  String toString() =>
      'Position($block+$offset, page $page, section ${section ?? '-'})';
}
