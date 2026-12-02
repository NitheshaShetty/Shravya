import 'package:meta/meta.dart';
import 'package:shravya_extract_core/shravya_extract_core.dart';

/// Name and version recorded in every manifest (spec 4.4). Bump the version
/// whenever extraction output changes, so stored maps can be regenerated.
const txtExtractorName = 'shravya-txt';
const txtExtractorVersion = '0.1.0';

/// Extracts a plain text file on the device (ST-04).
@immutable
class TxtExtractor implements Extractor {
  const TxtExtractor();

  @override
  Future<ExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) async {
    throw const ExtractionException(
      ExtractionErrors.internal,
      'TXT extraction is not written yet.',
    );
  }
}
