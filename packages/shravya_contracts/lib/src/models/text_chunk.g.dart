// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'text_chunk.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TextChunk _$TextChunkFromJson(Map<String, dynamic> json) => TextChunk(
  schemaVersion: json['schemaVersion'] as String,
  documentId: json['documentId'] as String,
  chunk: (json['chunk'] as num).toInt(),
  firstPage: (json['firstPage'] as num).toInt(),
  lastPage: (json['lastPage'] as num).toInt(),
  blocks: (json['blocks'] as List<dynamic>)
      .map((e) => Block.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$TextChunkToJson(TextChunk instance) => <String, dynamic>{
  'schemaVersion': instance.schemaVersion,
  'documentId': instance.documentId,
  'chunk': instance.chunk,
  'firstPage': instance.firstPage,
  'lastPage': instance.lastPage,
  'blocks': instance.blocks.map((e) => e.toJson()).toList(),
};

Block _$BlockFromJson(Map<String, dynamic> json) => Block(
  id: json['id'] as String,
  kind: $enumDecode(_$BlockKindEnumMap, json['kind']),
  text: json['text'] as String,
  page: (json['page'] as num).toInt(),
  section: json['section'] as String?,
  role: $enumDecode(_$BlockRoleEnumMap, json['role']),
  continues: json['continues'] as bool,
);

Map<String, dynamic> _$BlockToJson(Block instance) => <String, dynamic>{
  'id': instance.id,
  'kind': _$BlockKindEnumMap[instance.kind]!,
  'text': instance.text,
  'page': instance.page,
  'section': instance.section,
  'role': _$BlockRoleEnumMap[instance.role]!,
  'continues': instance.continues,
};

const _$BlockKindEnumMap = {
  BlockKind.heading: 'heading',
  BlockKind.paragraph: 'paragraph',
  BlockKind.listItem: 'listItem',
  BlockKind.tableRow: 'tableRow',
  BlockKind.caption: 'caption',
};

const _$BlockRoleEnumMap = {
  BlockRole.body: 'body',
  BlockRole.header: 'header',
  BlockRole.footer: 'footer',
  BlockRole.pageNumber: 'pageNumber',
  BlockRole.reference: 'reference',
};
