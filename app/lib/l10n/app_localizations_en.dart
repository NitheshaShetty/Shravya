// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Shravya';

  @override
  String get appNameDevanagari => 'श्रव्य';

  @override
  String get tabHome => 'Home';

  @override
  String get tabLibrary => 'Library';

  @override
  String get tabVoices => 'Voices';

  @override
  String get tabSettings => 'Settings';

  @override
  String get homeCardTitle => 'Turn a document into audio';

  @override
  String get homeCardLine => 'Coming soon';

  @override
  String get libraryTitle => 'Library';

  @override
  String get libraryPlaceholder => 'Your converted documents will appear here.';

  @override
  String get voicesTitle => 'Voices';

  @override
  String get voicesPlaceholder =>
      'The voices you can listen with will appear here.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get themeGroupLabel => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get themeHintSystemLight =>
      'Follows your phone setting. Currently light.';

  @override
  String get themeHintSystemDark =>
      'Follows your phone setting. Currently dark.';

  @override
  String get themeHintLight => 'Light theme on.';

  @override
  String get themeHintDark => 'Dark theme on. Easier on the eyes at night.';

  @override
  String versionLine(String version, String build) {
    return 'Version $version ($build)';
  }
}
