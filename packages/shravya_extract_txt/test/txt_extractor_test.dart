import 'package:shravya_extract_core/shravya_extract_core.dart';
import 'package:shravya_extract_txt/shravya_extract_txt.dart';
import 'package:test/test.dart';

void main() {
  test('implements the shared Extractor interface', () {
    expect(const TxtExtractor(), isA<Extractor>());
  });
}
