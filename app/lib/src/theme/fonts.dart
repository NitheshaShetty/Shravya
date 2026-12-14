// The licences of the bundled fonts (assets/fonts/README.md) and of the
// CLDR number rules (ST-29).
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _fontLicences = {
  'Manrope': 'assets/fonts/OFL-Manrope.txt',
  'Inter': 'assets/fonts/OFL-Inter.txt',
  'Noto Sans Devanagari': 'assets/fonts/OFL-NotoSansDevanagari.txt',
};

/// Adds the font licences to the app's licence page.
void registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final entry in _fontLicences.entries) {
      final text = await rootBundle.loadString(entry.value);
      yield LicenseEntryWithLineBreaks([entry.key], text);
    }
    // The number words of the natural voices (ST-29).
    yield LicenseEntryWithLineBreaks(
      ['Unicode CLDR'],
      await rootBundle.loadString('assets/licenses/Unicode-CLDR.txt'),
    );
  });
}
