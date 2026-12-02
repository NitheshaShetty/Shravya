/// TXT extraction (ST-04): plain text files to the ST-01 document map, with
/// virtual pages of about 400 words. Pure Dart, no network.
library;

export 'src/decoders.dart' show TxtEncoding;
export 'src/probe.dart' show ParagraphMode;
export 'src/txt_extractor.dart';
export 'src/virtual_paginator.dart' show VirtualPageSettings;
