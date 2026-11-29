// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'position.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Position _$PositionFromJson(Map<String, dynamic> json) => Position(
  schemaVersion: json['schemaVersion'] as String? ?? '1.0',
  documentId: json['documentId'] as String,
  fingerprint: json['fingerprint'] as String,
  block: json['block'] as String,
  offset: (json['offset'] as num).toInt(),
  page: (json['page'] as num).toInt(),
  section: json['section'] as String?,
  timeOffsetMs: (json['timeOffsetMs'] as num?)?.toInt(),
  updatedAt: json['updatedAt'] as String,
);

Map<String, dynamic> _$PositionToJson(Position instance) => <String, dynamic>{
  'schemaVersion': instance.schemaVersion,
  'documentId': instance.documentId,
  'fingerprint': instance.fingerprint,
  'block': instance.block,
  'offset': instance.offset,
  'page': instance.page,
  'section': instance.section,
  'timeOffsetMs': instance.timeOffsetMs,
  'updatedAt': instance.updatedAt,
};
