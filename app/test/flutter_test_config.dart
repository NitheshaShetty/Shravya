// Loads the app's real fonts before every test file, so sizes and screenshots
// use them instead of the square test font (task B5).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const appFonts = {
  'Manrope': 'assets/fonts/Manrope-Variable.ttf',
  'Inter': 'assets/fonts/Inter-Variable.ttf',
  'NotoSansDevanagari': 'assets/fonts/NotoSansDevanagari-Variable.ttf',
  // From the Flutter SDK (`uses-material-design`): the back arrow (ST-09).
  'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
};

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final MapEntry(key: family, value: path) in appFonts.entries) {
    final loader = FontLoader(family)..addFont(rootBundle.load(path));
    await loader.load();
  }
  await testMain();
}
