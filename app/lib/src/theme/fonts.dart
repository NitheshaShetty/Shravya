// The licences of the bundled fonts (assets/fonts/README.md).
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
  });
}
