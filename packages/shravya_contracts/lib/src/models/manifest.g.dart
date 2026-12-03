// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'manifest.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Manifest _$ManifestFromJson(Map<String, dynamic> json) => Manifest(
  schemaVersion: json['schemaVersion'] as String,
  documentId: json['documentId'] as String,
  fingerprint: json['fingerprint'] as String,
  source: SourceInfo.fromJson(json['source'] as Map<String, dynamic>),
  title: json['title'] as String,
  language: json['language'] as String,
  extractor: ExtractorInfo.fromJson(json['extractor'] as Map<String, dynamic>),
  createdAt: json['createdAt'] as String,
  pageKind: $enumDecode(_$PageKindEnumMap, json['pageKind']),
  chunkPages: (json['chunkPages'] as num).toInt(),
  totals: Totals.fromJson(json['totals'] as Map<String, dynamic>),
  hasSections: json['hasSections'] as bool,
  pages: (json['pages'] as List<dynamic>)
      .map((e) => PageInfo.fromJson(e as Map<String, dynamic>))
      .toList(),
  sections: (json['sections'] as List<dynamic>)
      .map((e) => Section.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$ManifestToJson(Manifest instance) => <String, dynamic>{
  'schemaVersion': instance.schemaVersion,
  'documentId': instance.documentId,
  'fingerprint': instance.fingerprint,
  'source': instance.source.toJson(),
  'title': instance.title,
  'language': instance.language,
  'extractor': instance.extractor.toJson(),
  'createdAt': instance.createdAt,
  'pageKind': _$PageKindEnumMap[instance.pageKind]!,
  'chunkPages': instance.chunkPages,
  'totals': instance.totals.toJson(),
  'hasSections': instance.hasSections,
  'pages': instance.pages.map((e) => e.toJson()).toList(),
  'sections': instance.sections.map((e) => e.toJson()).toList(),
};

const _$PageKindEnumMap = {
  PageKind.pdf: 'pdf',
  PageKind.approximate: 'approximate',
  PageKind.virtual: 'virtual',
};

SourceInfo _$SourceInfoFromJson(Map<String, dynamic> json) => SourceInfo(
  fileName: json['fileName'] as String,
  format: $enumDecode(_$SourceFormatEnumMap, json['format']),
  sizeBytes: (json['sizeBytes'] as num).toInt(),
);

Map<String, dynamic> _$SourceInfoToJson(SourceInfo instance) =>
    <String, dynamic>{
      'fileName': instance.fileName,
      'format': _$SourceFormatEnumMap[instance.format]!,
      'sizeBytes': instance.sizeBytes,
    };

const _$SourceFormatEnumMap = {
  SourceFormat.pdf: 'pdf',
  SourceFormat.docx: 'docx',
  SourceFormat.txt: 'txt',
  SourceFormat.pasted: 'pasted',
};

ExtractorInfo _$ExtractorInfoFromJson(Map<String, dynamic> json) =>
    ExtractorInfo(
      name: json['name'] as String,
      version: json['version'] as String,
    );

Map<String, dynamic> _$ExtractorInfoToJson(ExtractorInfo instance) =>
    <String, dynamic>{'name': instance.name, 'version': instance.version};

Totals _$TotalsFromJson(Map<String, dynamic> json) => Totals(
  pages: (json['pages'] as num).toInt(),
  sections: (json['sections'] as num).toInt(),
  words: (json['words'] as num).toInt(),
);

Map<String, dynamic> _$TotalsToJson(Totals instance) => <String, dynamic>{
  'pages': instance.pages,
  'sections': instance.sections,
  'words': instance.words,
};

PageInfo _$PageInfoFromJson(Map<String, dynamic> json) => PageInfo(
  n: (json['n'] as num).toInt(),
  label: json['label'] as String?,
  hasText: json['hasText'] as bool,
  blockCount: (json['blockCount'] as num).toInt(),
  content: $enumDecodeNullable(_$PageContentEnumMap, json['content']),
);

Map<String, dynamic> _$PageInfoToJson(PageInfo instance) => <String, dynamic>{
  'n': instance.n,
  'label': instance.label,
  'hasText': instance.hasText,
  'blockCount': instance.blockCount,
  'content': ?_$PageContentEnumMap[instance.content],
};

const _$PageContentEnumMap = {
  PageContent.text: 'text',
  PageContent.pictureOnly: 'pictureOnly',
  PageContent.blank: 'blank',
};

Section _$SectionFromJson(Map<String, dynamic> json) => Section(
  id: json['id'] as String,
  title: json['title'] as String,
  level: (json['level'] as num).toInt(),
  parent: json['parent'] as String?,
  startBlock: json['startBlock'] as String,
  startPage: (json['startPage'] as num).toInt(),
);

Map<String, dynamic> _$SectionToJson(Section instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'level': instance.level,
  'parent': instance.parent,
  'startBlock': instance.startBlock,
  'startPage': instance.startPage,
};
