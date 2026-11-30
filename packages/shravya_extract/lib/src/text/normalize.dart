import 'package:meta/meta.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Block text after normalisation, plus how many characters were dropped.
@immutable
class NormalizedText {
  const NormalizedText(this.text, this.unmapped);

  /// NFC, ligatures expanded, whitespace collapsed, trimmed. May be empty.
  final String text;

  /// Characters dropped because they had no usable Unicode mapping.
  final int unmapped;
}

/// Typographic ligatures U+FB00 to U+FB06 (plan 4.5). Full NFKC is not used,
/// because it would also change superscripts and similar characters.
const _ligatures = <int, String>{
  0xFB00: 'ff',
  0xFB01: 'fi',
  0xFB02: 'fl',
  0xFB03: 'ffi',
  0xFB04: 'ffl',
  0xFB05: 'st',
  0xFB06: 'st',
};

final _whitespace = RegExp(r'\s+');

/// True for code points that mean "no Unicode mapping" in PDF text:
/// NUL, the replacement character and the private-use area.
bool isUnmapped(int code) =>
    code == 0x0000 || code == 0xFFFD || (code >= 0xE000 && code <= 0xF8FF);

/// Normalises raw extracted text for one block (spec 4.3).
NormalizedText normalizeBlockText(String raw) {
  final out = StringBuffer();
  var unmapped = 0;
  for (final rune in raw.runes) {
    if (isUnmapped(rune)) {
      unmapped++;
      continue;
    }
    final lig = _ligatures[rune];
    if (lig != null) {
      out.write(lig);
    } else {
      out.writeCharCode(rune);
    }
  }
  final nfc = unorm.nfc(out.toString());
  return NormalizedText(nfc.replaceAll(_whitespace, ' ').trim(), unmapped);
}
