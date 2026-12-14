import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Shravya'**
  String get appName;

  /// The app name in Devanagari, shown beside the Latin name on Home.
  ///
  /// In en, this message translates to:
  /// **'श्रव्य'**
  String get appNameDevanagari;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// No description provided for @tabVoices.
  ///
  /// In en, this message translates to:
  /// **'Voices'**
  String get tabVoices;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @homeCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn a document into audio'**
  String get homeCardTitle;

  /// No description provided for @homeCardLine.
  ///
  /// In en, this message translates to:
  /// **'Pick a file, choose a voice, listen.'**
  String get homeCardLine;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @voicesTitle.
  ///
  /// In en, this message translates to:
  /// **'Voices'**
  String get voicesTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings: the privacy section's label (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacySection;

  /// Settings: the promise in the privacy section (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Your documents stay on this phone. Shravya has no account and never sends your documents.'**
  String get privacyLine;

  /// Settings: opens the privacy policy (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicyRow;

  /// Settings: the privacy policy row, to a screen reader (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Privacy policy, opens the policy'**
  String get privacyPolicyRowHint;

  /// The privacy policy screen's title (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicyTitle;

  /// The privacy policy screen: when the policy took effect (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Effective {date}'**
  String privacyEffective(String date);

  /// The privacy policy screen: before the public link (ST-25).
  ///
  /// In en, this message translates to:
  /// **'Also at:'**
  String get privacyLinkLabel;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// No description provided for @themeGroupLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeGroupLabel;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeHintSystemLight.
  ///
  /// In en, this message translates to:
  /// **'Follows your phone setting. Currently light.'**
  String get themeHintSystemLight;

  /// No description provided for @themeHintSystemDark.
  ///
  /// In en, this message translates to:
  /// **'Follows your phone setting. Currently dark.'**
  String get themeHintSystemDark;

  /// No description provided for @themeHintLight.
  ///
  /// In en, this message translates to:
  /// **'Light theme on.'**
  String get themeHintLight;

  /// No description provided for @themeHintDark.
  ///
  /// In en, this message translates to:
  /// **'Dark theme on. Easier on the eyes at night.'**
  String get themeHintDark;

  /// No description provided for @versionLine.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String versionLine(String version, String build);

  /// No description provided for @errorPdfEncryptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Protected file'**
  String get errorPdfEncryptedTitle;

  /// No description provided for @errorPdfEncryptedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is locked with a password.'**
  String get errorPdfEncryptedWhat;

  /// No description provided for @errorPdfEncryptedTodo.
  ///
  /// In en, this message translates to:
  /// **'Open it in another app, remove the password, and try again.'**
  String get errorPdfEncryptedTodo;

  /// No description provided for @errorDocxEncryptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Protected file'**
  String get errorDocxEncryptedTitle;

  /// No description provided for @errorDocxEncryptedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is locked with a password.'**
  String get errorDocxEncryptedWhat;

  /// No description provided for @errorDocxEncryptedTodo.
  ///
  /// In en, this message translates to:
  /// **'Open it in another app, remove the password, and try again.'**
  String get errorDocxEncryptedTodo;

  /// No description provided for @errorPdfCorruptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t open this file'**
  String get errorPdfCorruptedTitle;

  /// No description provided for @errorPdfCorruptedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file seems damaged or incomplete.'**
  String get errorPdfCorruptedWhat;

  /// No description provided for @errorPdfCorruptedTodo.
  ///
  /// In en, this message translates to:
  /// **'Try downloading it again, or open it in another app and save a new copy.'**
  String get errorPdfCorruptedTodo;

  /// No description provided for @errorDocxCorruptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t open this file'**
  String get errorDocxCorruptedTitle;

  /// No description provided for @errorDocxCorruptedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file seems damaged or incomplete.'**
  String get errorDocxCorruptedWhat;

  /// No description provided for @errorDocxCorruptedTodo.
  ///
  /// In en, this message translates to:
  /// **'Try downloading it again, or open it in another app and save a new copy.'**
  String get errorDocxCorruptedTodo;

  /// No description provided for @errorPdfTooLargeTitle.
  ///
  /// In en, this message translates to:
  /// **'File too large'**
  String get errorPdfTooLargeTitle;

  /// No description provided for @errorPdfTooLargeWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is too large. The limit is 50 MB and 2,000 pages.'**
  String get errorPdfTooLargeWhat;

  /// No description provided for @errorDocxTooLargeTitle.
  ///
  /// In en, this message translates to:
  /// **'File too large'**
  String get errorDocxTooLargeTitle;

  /// No description provided for @errorDocxTooLargeWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is too large. The limit is 50 MB and 2,000 pages.'**
  String get errorDocxTooLargeWhat;

  /// No description provided for @errorTxtTooLargeTitle.
  ///
  /// In en, this message translates to:
  /// **'File too large'**
  String get errorTxtTooLargeTitle;

  /// No description provided for @errorTxtTooLargeWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is too large. The limit is 50 MB and 2,000 pages.'**
  String get errorTxtTooLargeWhat;

  /// No description provided for @errorPdfUnsupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read this PDF'**
  String get errorPdfUnsupportedTitle;

  /// No description provided for @errorPdfUnsupportedWhat.
  ///
  /// In en, this message translates to:
  /// **'This kind of PDF isn\'t supported yet.'**
  String get errorPdfUnsupportedWhat;

  /// No description provided for @errorPdfUnsupportedTodo.
  ///
  /// In en, this message translates to:
  /// **'If you can, save it again as a normal PDF.'**
  String get errorPdfUnsupportedTodo;

  /// No description provided for @errorDocxUnsupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read this Word file'**
  String get errorDocxUnsupportedTitle;

  /// No description provided for @errorDocxUnsupportedWhat.
  ///
  /// In en, this message translates to:
  /// **'This kind of Word file isn\'t supported yet.'**
  String get errorDocxUnsupportedWhat;

  /// No description provided for @errorDocxUnsupportedTodo.
  ///
  /// In en, this message translates to:
  /// **'Open it in Word or Google Docs and save it again as .docx.'**
  String get errorDocxUnsupportedTodo;

  /// No description provided for @errorDocxLegacyDocTitle.
  ///
  /// In en, this message translates to:
  /// **'Old Word format'**
  String get errorDocxLegacyDocTitle;

  /// No description provided for @errorDocxLegacyDocWhat.
  ///
  /// In en, this message translates to:
  /// **'This is an older Word file (.doc).'**
  String get errorDocxLegacyDocWhat;

  /// No description provided for @errorDocxLegacyDocTodo.
  ///
  /// In en, this message translates to:
  /// **'Open it in Word or Google Docs and save it as .docx.'**
  String get errorDocxLegacyDocTodo;

  /// No description provided for @errorTxtUnsupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not a text file'**
  String get errorTxtUnsupportedTitle;

  /// No description provided for @errorTxtUnsupportedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file doesn\'t contain plain text.'**
  String get errorTxtUnsupportedWhat;

  /// No description provided for @errorTxtEncodingTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read the characters'**
  String get errorTxtEncodingTitle;

  /// No description provided for @errorTxtEncodingWhat.
  ///
  /// In en, this message translates to:
  /// **'The characters in this file couldn\'t be read.'**
  String get errorTxtEncodingWhat;

  /// No description provided for @errorTxtEncodingTodo.
  ///
  /// In en, this message translates to:
  /// **'Save it again as UTF-8 text.'**
  String get errorTxtEncodingTodo;

  /// No description provided for @errorExtractInternalTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorExtractInternalTitle;

  /// No description provided for @errorExtractInternalWhat.
  ///
  /// In en, this message translates to:
  /// **'The app couldn\'t read this file.'**
  String get errorExtractInternalWhat;

  /// No description provided for @errorExtractInternalTodo.
  ///
  /// In en, this message translates to:
  /// **'Please try again. If it keeps happening, report it.'**
  String get errorExtractInternalTodo;

  /// No description provided for @verdictEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to read'**
  String get verdictEmptyTitle;

  /// No description provided for @verdictEmptyWhat.
  ///
  /// In en, this message translates to:
  /// **'This document has no text.'**
  String get verdictEmptyWhat;

  /// No description provided for @verdictUnreadableTextTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read the text'**
  String get verdictUnreadableTextTitle;

  /// No description provided for @verdictUnreadableTextWhat.
  ///
  /// In en, this message translates to:
  /// **'The text in this PDF is stored in a way that can\'t be read.'**
  String get verdictUnreadableTextWhat;

  /// No description provided for @verdictUnreadableTextTodo.
  ///
  /// In en, this message translates to:
  /// **'Try another copy of the document.'**
  String get verdictUnreadableTextTodo;

  /// No description provided for @importNotSupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not a supported file'**
  String get importNotSupportedTitle;

  /// No description provided for @importNotSupportedWhat.
  ///
  /// In en, this message translates to:
  /// **'This file isn\'t a PDF, Word or text file.'**
  String get importNotSupportedWhat;

  /// No description provided for @importCantOpenTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t open this file'**
  String get importCantOpenTitle;

  /// No description provided for @importCantOpenWhat.
  ///
  /// In en, this message translates to:
  /// **'The app couldn\'t open this file.'**
  String get importCantOpenWhat;

  /// No description provided for @importCantOpenTodo.
  ///
  /// In en, this message translates to:
  /// **'Try choosing it again.'**
  String get importCantOpenTodo;

  /// No description provided for @importNoSpaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Not enough space'**
  String get importNoSpaceTitle;

  /// No description provided for @importNoSpaceWhat.
  ///
  /// In en, this message translates to:
  /// **'Your phone is out of space.'**
  String get importNoSpaceWhat;

  /// No description provided for @importNoSpaceTodo.
  ///
  /// In en, this message translates to:
  /// **'Free some up and try again.'**
  String get importNoSpaceTodo;

  /// No description provided for @importOldOrLockedWordTitle.
  ///
  /// In en, this message translates to:
  /// **'Old or protected Word file'**
  String get importOldOrLockedWordTitle;

  /// No description provided for @importOldOrLockedWordWhat.
  ///
  /// In en, this message translates to:
  /// **'This file is an older Word file (.doc) or is locked with a password.'**
  String get importOldOrLockedWordWhat;

  /// No description provided for @importOldOrLockedWordTodo.
  ///
  /// In en, this message translates to:
  /// **'Open it in Word or Google Docs, remove any password, and save it as .docx.'**
  String get importOldOrLockedWordTodo;

  /// No description provided for @verdictScannedTitle.
  ///
  /// In en, this message translates to:
  /// **'Scanned document'**
  String get verdictScannedTitle;

  /// No description provided for @verdictScannedWhat.
  ///
  /// In en, this message translates to:
  /// **'This looks like a scanned document or pictures of pages. Reading text from pictures isn\'t supported yet.'**
  String get verdictScannedWhat;

  /// No description provided for @verdictScannedTodo.
  ///
  /// In en, this message translates to:
  /// **'You can listen to the {count, plural, =1{1 page} other{{count} pages}} that have text.'**
  String verdictScannedTodo(int count);

  /// No description provided for @verdictReadablePicturePagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Some pages are pictures'**
  String get verdictReadablePicturePagesTitle;

  /// No description provided for @verdictReadablePicturePagesWhatOne.
  ///
  /// In en, this message translates to:
  /// **'Page {a} has no text to read.'**
  String verdictReadablePicturePagesWhatOne(int a);

  /// No description provided for @verdictReadablePicturePagesWhatTwo.
  ///
  /// In en, this message translates to:
  /// **'Pages {a} and {b} have no text to read.'**
  String verdictReadablePicturePagesWhatTwo(int a, int b);

  /// No description provided for @verdictReadablePicturePagesWhatThree.
  ///
  /// In en, this message translates to:
  /// **'Pages {a}, {b} and {c} have no text to read.'**
  String verdictReadablePicturePagesWhatThree(int a, int b, int c);

  /// No description provided for @verdictReadablePicturePagesWhatMore.
  ///
  /// In en, this message translates to:
  /// **'Pages {a}, {b}, {c} and {more} more have no text to read.'**
  String verdictReadablePicturePagesWhatMore(int a, int b, int c, int more);

  /// No description provided for @verdictReadablePicturePagesTodo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It will be skipped.} other{They will be skipped.}}'**
  String verdictReadablePicturePagesTodo(int count);

  /// No description provided for @homeChipPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get homeChipPdf;

  /// No description provided for @homeChipDocx.
  ///
  /// In en, this message translates to:
  /// **'DOCX'**
  String get homeChipDocx;

  /// No description provided for @homeChipTxt.
  ///
  /// In en, this message translates to:
  /// **'TXT'**
  String get homeChipTxt;

  /// The largest file the app takes.
  ///
  /// In en, this message translates to:
  /// **'up to {mb} MB'**
  String homeChipLimit(int mb);

  /// Screen-reader text for the chips.
  ///
  /// In en, this message translates to:
  /// **'PDF, DOCX or TXT, up to {mb} MB'**
  String homeFormatsLabel(int mb);

  /// No description provided for @chooseFileButton.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get chooseFileButton;

  /// Screen-reader label of the Choose a file button.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF, Word or text file'**
  String get chooseFileLabel;

  /// No description provided for @pasteTextButton.
  ///
  /// In en, this message translates to:
  /// **'Paste text'**
  String get pasteTextButton;

  /// Screen-reader label of the Paste text button.
  ///
  /// In en, this message translates to:
  /// **'Paste text to listen to'**
  String get pasteTextLabel;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Your document'**
  String get importTitle;

  /// No description provided for @docTypePdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get docTypePdf;

  /// No description provided for @docTypeDocx.
  ///
  /// In en, this message translates to:
  /// **'Word document'**
  String get docTypeDocx;

  /// No description provided for @docTypeTxt.
  ///
  /// In en, this message translates to:
  /// **'Text file'**
  String get docTypeTxt;

  /// No description provided for @sizeKb.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String sizeKb(String size);

  /// No description provided for @sizeMb.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String sizeMb(String size);

  /// Size and type under the file name.
  ///
  /// In en, this message translates to:
  /// **'{size} · {type}'**
  String fileDetails(String size, String type);

  /// Screen-reader text of the file card.
  ///
  /// In en, this message translates to:
  /// **'{name}, {size}, {type}'**
  String fileCardLabel(String name, String size, String type);

  /// No description provided for @checkedLine.
  ///
  /// In en, this message translates to:
  /// **'The file looks fine. Tap Continue to read it.'**
  String get checkedLine;

  /// Import: reading has started, the page count is not known yet (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Preparing document...'**
  String get importPreparing;

  /// Import and Library: reading progress (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Reading page {page} of {count}'**
  String importReadingPage(int page, int count);

  /// Import and Library: reading a text file or pasted text, whose page count is an estimate (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Reading...'**
  String get importReadingText;

  /// Import: reading progress for a screen reader, at each quarter (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Reading, {percent} percent'**
  String importReadingPercent(int percent);

  /// Import: reading ended and the document can be listened to (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Your document is ready.'**
  String get importReady;

  /// Import: opens the ready document's preview (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get importOpen;

  /// Import: the person cancelled reading (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Reading cancelled.'**
  String get importCancelled;

  /// Import: reads the kept copy again after Cancel (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get importReadAgain;

  /// A message when reading failed while the person was on another tab (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read {name}.'**
  String importFailedAway(String name);

  /// Opens the import screen with the reason reading failed (ST-20).
  ///
  /// In en, this message translates to:
  /// **'See why'**
  String get importSeeWhy;

  /// Import: reads the kept copy again after a failure that may not repeat (ST-20).
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get importTryAgain;

  /// No description provided for @removeButton.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeButton;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @cancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelButton;

  /// No description provided for @chooseAnotherButton.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get chooseAnotherButton;

  /// No description provided for @listenTextPagesButton.
  ///
  /// In en, this message translates to:
  /// **'Listen to the {count, plural, =1{1 page} other{{count} pages}} with text'**
  String listenTextPagesButton(int count);

  /// No description provided for @pasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste text'**
  String get pasteTitle;

  /// No description provided for @pasteFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Text to listen to'**
  String get pasteFieldLabel;

  /// No description provided for @pasteHint.
  ///
  /// In en, this message translates to:
  /// **'Paste or type the text you want to listen to.'**
  String get pasteHint;

  /// No description provided for @pasteButton.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get pasteButton;

  /// No description provided for @pasteNothing.
  ///
  /// In en, this message translates to:
  /// **'There is no text to paste.'**
  String get pasteNothing;

  /// Name of a pasted text whose first line is empty.
  ///
  /// In en, this message translates to:
  /// **'Pasted text'**
  String get pastedDefaultTitle;

  /// No description provided for @openingLine.
  ///
  /// In en, this message translates to:
  /// **'Opening file...'**
  String get openingLine;

  /// Ends the import flow after Ready (the document is not kept until the library, ST-18).
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneButton;

  /// PDF page count in the preview header.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String previewPages(int count);

  /// Word page count: approximate (PRD 8.7.1).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{about 1 page} other{about {count} pages}}'**
  String previewPagesApprox(int count);

  /// Text file page count: virtual pages (PRD 8.7.1).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 virtual page} other{{count} virtual pages}}'**
  String previewPagesVirtual(int count);

  /// No description provided for @previewSections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 section} other{{count} sections}}'**
  String previewSections(int count);

  /// No description provided for @listenLessThanMinute.
  ///
  /// In en, this message translates to:
  /// **'less than 1 min'**
  String get listenLessThanMinute;

  /// No description provided for @listenMinutes.
  ///
  /// In en, this message translates to:
  /// **'approx. {minutes} min'**
  String listenMinutes(int minutes);

  /// No description provided for @listenHours.
  ///
  /// In en, this message translates to:
  /// **'approx. {hours} h'**
  String listenHours(int hours);

  /// No description provided for @listenHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'approx. {hours} h {minutes} min'**
  String listenHoursMinutes(int hours, int minutes);

  /// No description provided for @previewPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String previewPage(int page);

  /// No description provided for @previewPagePrinted.
  ///
  /// In en, this message translates to:
  /// **'Page {page} (printed {label})'**
  String previewPagePrinted(int page, String label);

  /// No description provided for @previewPageApprox.
  ///
  /// In en, this message translates to:
  /// **'Page {page} (approx.)'**
  String previewPageApprox(int page);

  /// No description provided for @previewPageVirtual.
  ///
  /// In en, this message translates to:
  /// **'Virtual page {page}'**
  String previewPageVirtual(int page);

  /// No description provided for @previewRoleHeader.
  ///
  /// In en, this message translates to:
  /// **'Header'**
  String get previewRoleHeader;

  /// No description provided for @previewRoleFooter.
  ///
  /// In en, this message translates to:
  /// **'Footer'**
  String get previewRoleFooter;

  /// No description provided for @previewRolePageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page number'**
  String get previewRolePageNumber;

  /// No description provided for @previewRoleReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get previewRoleReference;

  /// Screen reader text for a block that is not spoken.
  ///
  /// In en, this message translates to:
  /// **'{role}, skipped'**
  String previewSkippedLabel(String role);

  /// No description provided for @previewShowSkipped.
  ///
  /// In en, this message translates to:
  /// **'Show skipped text'**
  String get previewShowSkipped;

  /// No description provided for @previewNoText.
  ///
  /// In en, this message translates to:
  /// **'No text on this page'**
  String get previewNoText;

  /// No description provided for @previewBroken.
  ///
  /// In en, this message translates to:
  /// **'This part couldn\'t be shown'**
  String get previewBroken;

  /// No description provided for @previewLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading page {page}'**
  String previewLoading(int page);

  /// No description provided for @previewStartsAtPage.
  ///
  /// In en, this message translates to:
  /// **'Starts at page {page}'**
  String previewStartsAtPage(int page);

  /// No description provided for @previewStartsAtBeginning.
  ///
  /// In en, this message translates to:
  /// **'Starts at the beginning'**
  String get previewStartsAtBeginning;

  /// No description provided for @previewStartsHere.
  ///
  /// In en, this message translates to:
  /// **'Starts here'**
  String get previewStartsHere;

  /// No description provided for @previewStartHere.
  ///
  /// In en, this message translates to:
  /// **'Start listening from here'**
  String get previewStartHere;

  /// Screen reader action hint: "Double-tap to choose where listening starts".
  ///
  /// In en, this message translates to:
  /// **'choose where listening starts'**
  String get previewChooseStartHint;

  /// No description provided for @previewBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get previewBack;

  /// No description provided for @startFromTitle.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get startFromTitle;

  /// No description provided for @startFromSectionTab.
  ///
  /// In en, this message translates to:
  /// **'Section'**
  String get startFromSectionTab;

  /// No description provided for @startFromPageTab.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get startFromPageTab;

  /// Page of a section in the section list.
  ///
  /// In en, this message translates to:
  /// **'p. {page}'**
  String startFromSectionPage(int page);

  /// Screen reader text for a section row.
  ///
  /// In en, this message translates to:
  /// **'{title}, page {page}'**
  String startFromSectionRowLabel(String title, int page);

  /// No description provided for @startFromAllSections.
  ///
  /// In en, this message translates to:
  /// **'All sections ({count})'**
  String startFromAllSections(int count);

  /// No description provided for @startFromAllSectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'All sections'**
  String get startFromAllSectionsTitle;

  /// No description provided for @startFromNoSections.
  ///
  /// In en, this message translates to:
  /// **'No sections were found in this document. Choose a page instead.'**
  String get startFromNoSections;

  /// No description provided for @startFromStartAtPage.
  ///
  /// In en, this message translates to:
  /// **'Start at page'**
  String get startFromStartAtPage;

  /// No description provided for @startFromRangePdf.
  ///
  /// In en, this message translates to:
  /// **'Page 1 to {count}'**
  String startFromRangePdf(int count);

  /// No description provided for @startFromRangeApprox.
  ///
  /// In en, this message translates to:
  /// **'Page 1 to {count} (approx.)'**
  String startFromRangeApprox(int count);

  /// No description provided for @startFromRangeVirtual.
  ///
  /// In en, this message translates to:
  /// **'Virtual page 1 to {count}'**
  String startFromRangeVirtual(int count);

  /// No description provided for @startFromPdfPage.
  ///
  /// In en, this message translates to:
  /// **'PDF page {page}'**
  String startFromPdfPage(int page);

  /// No description provided for @startFromPdfPagePrinted.
  ///
  /// In en, this message translates to:
  /// **'PDF page {page} (printed {label})'**
  String startFromPdfPagePrinted(int page, String label);

  /// Where a typed page is: the section and the page label.
  ///
  /// In en, this message translates to:
  /// **'In {section} · {page}'**
  String startFromHintIn(String section, String page);

  /// No description provided for @startFromPageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a page from 1 to {count}'**
  String startFromPageInvalid(int count);

  /// No description provided for @startFromEndInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an end page from {start} to {count}'**
  String startFromEndInvalid(int start, int count);

  /// No description provided for @startFromOnlySection.
  ///
  /// In en, this message translates to:
  /// **'Play only this section, then stop'**
  String get startFromOnlySection;

  /// No description provided for @startFromStopAtPage.
  ///
  /// In en, this message translates to:
  /// **'Stop at page'**
  String get startFromStopAtPage;

  /// No description provided for @startFromEndPage.
  ///
  /// In en, this message translates to:
  /// **'End page'**
  String get startFromEndPage;

  /// No description provided for @startFromButtonSection.
  ///
  /// In en, this message translates to:
  /// **'Start from {section}'**
  String startFromButtonSection(String section);

  /// No description provided for @startFromButtonSectionOnly.
  ///
  /// In en, this message translates to:
  /// **'Play {section} only'**
  String startFromButtonSectionOnly(String section);

  /// No description provided for @startFromButtonPage.
  ///
  /// In en, this message translates to:
  /// **'Start from page {page}'**
  String startFromButtonPage(int page);

  /// No description provided for @startFromButtonRange.
  ///
  /// In en, this message translates to:
  /// **'Play pages {start} to {end}'**
  String startFromButtonRange(int start, int end);

  /// No description provided for @startFromButtonInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid page'**
  String get startFromButtonInvalid;

  /// No description provided for @startFromSkippedPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} has no text to read. Starts at page {start}.'**
  String startFromSkippedPage(int page, int start);

  /// No description provided for @startFromSkippedPages.
  ///
  /// In en, this message translates to:
  /// **'Pages {first} to {last} have no text to read. Starts at page {start}.'**
  String startFromSkippedPages(int first, int last, int start);

  /// No description provided for @startFromNoTextFrom.
  ///
  /// In en, this message translates to:
  /// **'No text to read from page {page} on.'**
  String startFromNoTextFrom(int page);

  /// No description provided for @startFromNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to read in this part.'**
  String get startFromNothing;

  /// No description provided for @previewStartsAtSection.
  ///
  /// In en, this message translates to:
  /// **'Starts at {section} (page {page})'**
  String previewStartsAtSection(String section, int page);

  /// No description provided for @previewPlaysSection.
  ///
  /// In en, this message translates to:
  /// **'Plays {section} only (pages {start} to {end})'**
  String previewPlaysSection(String section, int start, int end);

  /// No description provided for @previewPlaysSectionPage.
  ///
  /// In en, this message translates to:
  /// **'Plays {section} only (page {page})'**
  String previewPlaysSectionPage(String section, int page);

  /// No description provided for @previewPlaysPages.
  ///
  /// In en, this message translates to:
  /// **'Plays pages {start} to {end}'**
  String previewPlaysPages(int start, int end);

  /// No description provided for @previewPlaysPage.
  ///
  /// In en, this message translates to:
  /// **'Plays page {page} only'**
  String previewPlaysPage(int page);

  /// No description provided for @previewEndsHere.
  ///
  /// In en, this message translates to:
  /// **'Ends here'**
  String get previewEndsHere;

  /// No description provided for @previewStartFromBeginning.
  ///
  /// In en, this message translates to:
  /// **'Start from the beginning'**
  String get previewStartFromBeginning;

  /// No description provided for @voicesAllLanguages.
  ///
  /// In en, this message translates to:
  /// **'All languages'**
  String get voicesAllLanguages;

  /// No description provided for @voicesLanguageCount.
  ///
  /// In en, this message translates to:
  /// **'{language} · {count}'**
  String voicesLanguageCount(String language, int count);

  /// A voice whose phone name is a code, such as "English (India) voice 2".
  ///
  /// In en, this message translates to:
  /// **'{language} voice {number}'**
  String voicesNumbered(String language, int number);

  /// Two voices with the same name in one language.
  ///
  /// In en, this message translates to:
  /// **'{name} {number}'**
  String voicesNameNumbered(String name, int number);

  /// No description provided for @voicesHighQuality.
  ///
  /// In en, this message translates to:
  /// **'High quality'**
  String get voicesHighQuality;

  /// No description provided for @voicesStandardQuality.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get voicesStandardQuality;

  /// No description provided for @voicesNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Needs internet'**
  String get voicesNeedsInternet;

  /// No description provided for @voicesDefaultTag.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get voicesDefaultTag;

  /// No description provided for @voicesThisDocumentTag.
  ///
  /// In en, this message translates to:
  /// **'This document'**
  String get voicesThisDocumentTag;

  /// No description provided for @voicesHear.
  ///
  /// In en, this message translates to:
  /// **'Hear {name}'**
  String voicesHear(String name);

  /// No description provided for @voicesStop.
  ///
  /// In en, this message translates to:
  /// **'Stop {name}'**
  String voicesStop(String name);

  /// No description provided for @voicesNowDefault.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your default voice'**
  String voicesNowDefault(String name);

  /// No description provided for @voicesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading voices…'**
  String get voicesLoading;

  /// No description provided for @voicesNone.
  ///
  /// In en, this message translates to:
  /// **'No voices were found on this phone.'**
  String get voicesNone;

  /// No description provided for @voicesGetAny.
  ///
  /// In en, this message translates to:
  /// **'Get voices'**
  String get voicesGetAny;

  /// No description provided for @voicesIosDirections.
  ///
  /// In en, this message translates to:
  /// **'Add voices in Settings, Accessibility, Spoken Content, Voices.'**
  String get voicesIosDirections;

  /// No description provided for @voicesMoreQuestion.
  ///
  /// In en, this message translates to:
  /// **'Don\'t see your language?'**
  String get voicesMoreQuestion;

  /// No description provided for @voicesGetMore.
  ///
  /// In en, this message translates to:
  /// **'Get more voices'**
  String get voicesGetMore;

  /// No description provided for @voicesGetMoreHint.
  ///
  /// In en, this message translates to:
  /// **'Get more voices, opens your phone\'s speech settings'**
  String get voicesGetMoreHint;

  /// No description provided for @voicesMoreIos.
  ///
  /// In en, this message translates to:
  /// **'Don\'t see your language? Add voices in Settings, Accessibility, Spoken Content, Voices.'**
  String get voicesMoreIos;

  /// No description provided for @voicesMissing.
  ///
  /// In en, this message translates to:
  /// **'{old} is no longer on this phone. Shravya will use {instead} instead.'**
  String voicesMissing(String old, String instead);

  /// No description provided for @voicesChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another'**
  String get voicesChooseAnother;

  /// No description provided for @voicesSampleFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play the sample.'**
  String get voicesSampleFailed;

  /// No description provided for @voicesSampleNetwork.
  ///
  /// In en, this message translates to:
  /// **'Needs internet. Try again when you\'re online.'**
  String get voicesSampleNetwork;

  /// Spoken by English voices as their sample.
  ///
  /// In en, this message translates to:
  /// **'Hello. This is how your documents will sound.'**
  String get voicesSampleEnglish;

  /// Spoken by Hindi voices as their sample. Always Hindi.
  ///
  /// In en, this message translates to:
  /// **'नमस्ते। आपके दस्तावेज़ ऐसे सुनाई देंगे।'**
  String get voicesSampleHindi;

  /// No description provided for @previewVoiceLine.
  ///
  /// In en, this message translates to:
  /// **'{name} · {language}'**
  String previewVoiceLine(String name, String language);

  /// No description provided for @previewVoiceChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get previewVoiceChange;

  /// No description provided for @previewVoiceChangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Change the voice for this document, now {name}'**
  String previewVoiceChangeLabel(String name);

  /// No description provided for @previewGetLanguageVoice.
  ///
  /// In en, this message translates to:
  /// **'Get a {language} voice'**
  String previewGetLanguageVoice(String language);

  /// No description provided for @previewNoLanguageVoice.
  ///
  /// In en, this message translates to:
  /// **'No {language} voice on this phone.'**
  String previewNoLanguageVoice(String language);

  /// No description provided for @documentVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice for this document'**
  String get documentVoiceTitle;

  /// No description provided for @readingPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get readingPlay;

  /// No description provided for @readingPlaySectionOnly.
  ///
  /// In en, this message translates to:
  /// **'Play {section} only'**
  String readingPlaySectionOnly(String section);

  /// No description provided for @readingPlayPages.
  ///
  /// In en, this message translates to:
  /// **'Play pages {start} to {end}'**
  String readingPlayPages(int start, int end);

  /// No description provided for @readingPlayPage.
  ///
  /// In en, this message translates to:
  /// **'Play page {page} only'**
  String readingPlayPage(int page);

  /// No description provided for @readingPlayAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get readingPlayAgain;

  /// No description provided for @readingPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get readingPause;

  /// No description provided for @readingResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get readingResume;

  /// No description provided for @readingStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get readingStop;

  /// No description provided for @readingPauseLabel.
  ///
  /// In en, this message translates to:
  /// **'Pause reading'**
  String get readingPauseLabel;

  /// No description provided for @readingResumeLabel.
  ///
  /// In en, this message translates to:
  /// **'Resume reading'**
  String get readingResumeLabel;

  /// No description provided for @readingStopLabel.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get readingStopLabel;

  /// No description provided for @readingStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get readingStarting;

  /// No description provided for @readingSpeedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed, {speed}'**
  String readingSpeedLabel(String speed);

  /// No description provided for @readingPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {count}'**
  String readingPageOf(int page, int count);

  /// No description provided for @readingPageOfApprox.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of about {count}'**
  String readingPageOfApprox(int page, int count);

  /// No description provided for @readingPageOfVirtual.
  ///
  /// In en, this message translates to:
  /// **'Virtual page {page} of {count}'**
  String readingPageOfVirtual(int page, int count);

  /// No description provided for @readingWhere.
  ///
  /// In en, this message translates to:
  /// **'{page} · {section}'**
  String readingWhere(String page, String section);

  /// No description provided for @readingFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished.'**
  String get readingFinished;

  /// No description provided for @readingFinishedSection.
  ///
  /// In en, this message translates to:
  /// **'Finished {section}.'**
  String readingFinishedSection(String section);

  /// No description provided for @readingFinishedPages.
  ///
  /// In en, this message translates to:
  /// **'Finished pages {start} to {end}.'**
  String readingFinishedPages(int start, int end);

  /// No description provided for @readingFinishedPage.
  ///
  /// In en, this message translates to:
  /// **'Finished page {page}.'**
  String readingFinishedPage(int page);

  /// No description provided for @readingSkippedPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} has no text. Skipped.'**
  String readingSkippedPage(int page);

  /// No description provided for @readingSkippedPages.
  ///
  /// In en, this message translates to:
  /// **'Pages {first} to {last} have no text. Skipped.'**
  String readingSkippedPages(int first, int last);

  /// No description provided for @readingFailed.
  ///
  /// In en, this message translates to:
  /// **'Reading stopped. Try again.'**
  String get readingFailed;

  /// No description provided for @readingBackToText.
  ///
  /// In en, this message translates to:
  /// **'Back to where it\'s reading'**
  String get readingBackToText;

  /// No description provided for @previewVoiceSpeed.
  ///
  /// In en, this message translates to:
  /// **'{line} · {speed}'**
  String previewVoiceSpeed(String line, String speed);

  /// No description provided for @playerMinimise.
  ///
  /// In en, this message translates to:
  /// **'Minimise player'**
  String get playerMinimise;

  /// No description provided for @playerViewGroup.
  ///
  /// In en, this message translates to:
  /// **'Display mode'**
  String get playerViewGroup;

  /// No description provided for @playerViewText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get playerViewText;

  /// No description provided for @playerViewWave.
  ///
  /// In en, this message translates to:
  /// **'Wave'**
  String get playerViewWave;

  /// No description provided for @playerMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get playerMore;

  /// No description provided for @playerReadBy.
  ///
  /// In en, this message translates to:
  /// **'Read by {voice}'**
  String playerReadBy(String voice);

  /// No description provided for @playerSectionOf.
  ///
  /// In en, this message translates to:
  /// **'Section {n} of {count}'**
  String playerSectionOf(int n, int count);

  /// No description provided for @playerTitleLine.
  ///
  /// In en, this message translates to:
  /// **'{title} · {page}'**
  String playerTitleLine(String title, String page);

  /// No description provided for @playerPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String playerPage(int page);

  /// No description provided for @playerSectionEnds.
  ///
  /// In en, this message translates to:
  /// **'Section ends p. {page}'**
  String playerSectionEnds(int page);

  /// No description provided for @playerRangeEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends p. {page}'**
  String playerRangeEnds(int page);

  /// No description provided for @playerPreviousSection.
  ///
  /// In en, this message translates to:
  /// **'Previous section'**
  String get playerPreviousSection;

  /// No description provided for @playerNextSection.
  ///
  /// In en, this message translates to:
  /// **'Next section'**
  String get playerNextSection;

  /// No description provided for @playerBack.
  ///
  /// In en, this message translates to:
  /// **'Back {seconds} seconds'**
  String playerBack(int seconds);

  /// No description provided for @playerForward.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds} seconds'**
  String playerForward(int seconds);

  /// No description provided for @playerOpen.
  ///
  /// In en, this message translates to:
  /// **'Open player'**
  String get playerOpen;

  /// The name of the media notification channel in the phone's settings (ST-15).
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get mediaChannel;

  /// The second line on the lock screen and in the notification (ST-15).
  ///
  /// In en, this message translates to:
  /// **'{section} · Page {page} of {count}'**
  String mediaLine(String section, int page, int count);

  /// No description provided for @mediaLinePage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {count}'**
  String mediaLinePage(int page, int count);

  /// The player's button that opens the Go to sheet (ST-16).
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get goToButton;

  /// No description provided for @goToTitle.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get goToTitle;

  /// No description provided for @goToPageLabel.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get goToPageLabel;

  /// No description provided for @goToPageButton.
  ///
  /// In en, this message translates to:
  /// **'Go to page {page}'**
  String goToPageButton(int page);

  /// Marks the section being read in the Go to list.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get goToNow;

  /// Screen reader text for the section being read.
  ///
  /// In en, this message translates to:
  /// **'{row}, now playing'**
  String goToSectionRowNow(String row);

  /// No description provided for @goToJumpedFrom.
  ///
  /// In en, this message translates to:
  /// **'Jumped from page {page}'**
  String goToJumpedFrom(int page);

  /// No description provided for @goToReturn.
  ///
  /// In en, this message translates to:
  /// **'Return to where you were'**
  String get goToReturn;

  /// The saved place no longer fitted the document (ST-17).
  ///
  /// In en, this message translates to:
  /// **'Your place moved to page {page}.'**
  String resumePlaceMoved(int page);

  /// Home: the heading above the kept document's card (ST-17).
  ///
  /// In en, this message translates to:
  /// **'Continue listening'**
  String get continueTitle;

  /// Home card: the saved place, the section then the page words.
  ///
  /// In en, this message translates to:
  /// **'{section} · {page}'**
  String continuePlace(String section, String page);

  /// Home card: reading reached the end.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get continueFinished;

  /// Home card: the voice and the speed.
  ///
  /// In en, this message translates to:
  /// **'Voice: {voice} · {language} · {speed}'**
  String continueVoice(String voice, String language, String speed);

  /// Home card: a voice without a readable name (its label has the language).
  ///
  /// In en, this message translates to:
  /// **'Voice: {voice} · {speed}'**
  String continueVoiceShort(String voice, String speed);

  /// Home card: the Play button, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Resume playback'**
  String get continueResume;

  /// Home card: the Pause button, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Pause playback'**
  String get continuePause;

  /// Home card, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'{title}, {place}, voice {voice}. Opens the text.'**
  String continueCardLabel(String title, String place, String voice);

  /// Home card, to a screen reader, before the voice is known.
  ///
  /// In en, this message translates to:
  /// **'{title}, {place}. Opens the text.'**
  String continueCardLabelNoVoice(String title, String place);

  /// Library: a sort, and the sort button when it is in use.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get librarySortPlayed;

  /// Library: a sort, and the sort button when it is in use.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get librarySortAdded;

  /// Library: the sort button, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Sort: {sort}'**
  String librarySortLabel(String sort);

  /// Library: the search field hint.
  ///
  /// In en, this message translates to:
  /// **'Search your documents'**
  String get librarySearchHint;

  /// Library: the search field, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get librarySearchLabel;

  /// Library: the button that empties the search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get librarySearchClear;

  /// Library: a filter chip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryFilterAll;

  /// Library: a filter chip: the import being read.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get libraryFilterProcessing;

  /// Library: a filter chip: listened to the end.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get libraryFilterCompleted;

  /// Library: a filter chip.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get libraryFilterFavorites;

  /// Library: shown when there are no documents.
  ///
  /// In en, this message translates to:
  /// **'Your documents will appear here'**
  String get libraryEmpty;

  /// Library: starts an import from the empty Library.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get libraryEmptyButton;

  /// Library: shown when a filter or search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No documents match'**
  String get libraryNoMatch;

  /// Library: clears the filter and the search.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get libraryShowAll;

  /// Library: the label on the open document.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get libraryOpen;

  /// Library: the import being read, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'{name}, {status}, opens the import.'**
  String libraryReadingLabel(String name, String status);

  /// Library: under the last item: how many documents and the space they use.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}} · {size} on this phone'**
  String libraryStorage(int count, String size);

  /// Library: a tapped item whose files are gone.
  ///
  /// In en, this message translates to:
  /// **'This document can\'t be opened. Delete it?'**
  String get libraryCantOpen;

  /// Library: the Delete button in a dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get libraryDeleteButton;

  /// Library: a document's page count (PDF).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String libraryPagesPdf(int count);

  /// Library: a document's page count (DOCX, approximate).
  ///
  /// In en, this message translates to:
  /// **'about {count, plural, =1{1 page} other{{count} pages}}'**
  String libraryPagesApprox(int count);

  /// Library: a document's page count (TXT).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 virtual page} other{{count} virtual pages}}'**
  String libraryPagesVirtual(int count);

  /// Library: the line of a document never played.
  ///
  /// In en, this message translates to:
  /// **'Not started · {pages}'**
  String libraryNotStartedLine(String pages);

  /// Library: the saved place, in a section (PDF).
  ///
  /// In en, this message translates to:
  /// **'{section}, page {page} of {count}'**
  String libraryPlacePdf(String section, int page, int count);

  /// Library: the saved place, in a section (DOCX).
  ///
  /// In en, this message translates to:
  /// **'{section}, page {page} of about {count}'**
  String libraryPlaceApprox(String section, int page, int count);

  /// Library: the saved place, in a section (TXT).
  ///
  /// In en, this message translates to:
  /// **'{section}, virtual page {page} of {count}'**
  String libraryPlaceVirtual(String section, int page, int count);

  /// Library: the "Start from" choice: one section.
  ///
  /// In en, this message translates to:
  /// **'{section} only'**
  String libraryScopeSection(String section);

  /// Library: the "Start from" choice: a page range.
  ///
  /// In en, this message translates to:
  /// **'Pages {start} to {end} only'**
  String libraryScopePages(int start, int end);

  /// Library: the "Start from" choice: one page.
  ///
  /// In en, this message translates to:
  /// **'Page {page} only'**
  String libraryScopePage(int page);

  /// Library: the place line and the voice.
  ///
  /// In en, this message translates to:
  /// **'{line} · {voice}'**
  String libraryWithVoice(String line, String voice);

  /// Library: the status of a document never played.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get libraryNotStarted;

  /// Library: the status of a document listened to the end.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get libraryCompleted;

  /// Library: the status: where reading goes on.
  ///
  /// In en, this message translates to:
  /// **'Resume from {section}'**
  String libraryResumeFrom(String section);

  /// Library: the status, with no sections.
  ///
  /// In en, this message translates to:
  /// **'Resume from page {page}'**
  String libraryResumeFromPage(int page);

  /// Library: the date added ("5 Dec").
  ///
  /// In en, this message translates to:
  /// **'Added {date}'**
  String libraryAdded(String date);

  /// Library: the date added.
  ///
  /// In en, this message translates to:
  /// **'Added today'**
  String get libraryAddedToday;

  /// Library: the date added.
  ///
  /// In en, this message translates to:
  /// **'Added yesterday'**
  String get libraryAddedYesterday;

  /// Library: the date added, to a screen reader ("5 December").
  ///
  /// In en, this message translates to:
  /// **'added {date}'**
  String libraryAddedSpoken(String date);

  /// Library: the date added, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'added today'**
  String get libraryAddedTodaySpoken;

  /// Library: the date added, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'added yesterday'**
  String get libraryAddedYesterdaySpoken;

  /// Library: the voice, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'voice {voice}'**
  String libraryVoiceSpoken(String voice);

  /// Library: a favourite, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'favourite'**
  String get libraryFavouriteSpoken;

  /// Library: the open document, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get libraryOpenSpoken;

  /// Library: what tapping an item does, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Opens the text.'**
  String get libraryCardHint;

  /// Library: the More button, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'More options for {title}'**
  String libraryMore(String title);

  /// Library: the item menu: rename the document.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get libraryMenuRename;

  /// Library: the rename dialog title.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get libraryRenameTitle;

  /// Library: the rename field, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get libraryRenameField;

  /// Library: saves the new name.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get libraryRenameSave;

  /// Library: the rename field is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get libraryRenameEmpty;

  /// Library: a rename or favourite that could not be saved.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the change.'**
  String get librarySaveFailed;

  /// Library: the item menu: star the document.
  ///
  /// In en, this message translates to:
  /// **'Add to favourites'**
  String get libraryMenuFavouriteAdd;

  /// Library: the item menu: unstar the document.
  ///
  /// In en, this message translates to:
  /// **'Remove from favourites'**
  String get libraryMenuFavouriteRemove;

  /// Library: the item menu: delete the document.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get libraryMenuDelete;

  /// Library: the message after starring.
  ///
  /// In en, this message translates to:
  /// **'Added to favourites'**
  String get libraryFavouriteAdded;

  /// Library: the message after unstarring.
  ///
  /// In en, this message translates to:
  /// **'Removed from favourites'**
  String get libraryFavouriteRemoved;

  /// Library: the delete confirmation title.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"?'**
  String libraryDeleteTitle(String title);

  /// Library: the delete confirmation text.
  ///
  /// In en, this message translates to:
  /// **'Its text, its place and its settings are removed from this phone.'**
  String get libraryDeleteBody;

  /// Library: the item menu: choose where to start reading.
  ///
  /// In en, this message translates to:
  /// **'Resume from…'**
  String get libraryMenuResumeFrom;

  /// Library: the "Resume from…" sheet title.
  ///
  /// In en, this message translates to:
  /// **'Resume from'**
  String get libraryResumeTitle;

  /// Library: the sheet's first row: the saved place, in a section.
  ///
  /// In en, this message translates to:
  /// **'Last position: {section}, page {page}'**
  String libraryResumeLastSection(String section, int page);

  /// Library: the sheet's first row: the saved place.
  ///
  /// In en, this message translates to:
  /// **'Last position: page {page}'**
  String libraryResumeLastPage(int page);

  /// Library: the sheet's first row, for a document never played.
  ///
  /// In en, this message translates to:
  /// **'Start: page {page}'**
  String libraryResumeStart(int page);

  /// Library: the sheet's first row, for a document listened to the end.
  ///
  /// In en, this message translates to:
  /// **'From the start'**
  String get libraryResumeAgain;

  /// Player: the sleep timer button, with no timer set.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get sleepButton;

  /// Player: the sleep timer button, set to the end of the section.
  ///
  /// In en, this message translates to:
  /// **'Section'**
  String get sleepSectionShort;

  /// The sleep timer sheet's heading.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTitle;

  /// Sleep timer: a fixed time.
  ///
  /// In en, this message translates to:
  /// **'{n} minutes'**
  String sleepMinutes(int n);

  /// Sleep timer: stop when the section ends.
  ///
  /// In en, this message translates to:
  /// **'End of section'**
  String get sleepEndOfSection;

  /// Sleep timer: type the minutes.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get sleepCustom;

  /// Sleep timer: the Custom row when a typed time is in use.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Custom: 1 minute} other{Custom: {n} minutes}}'**
  String sleepCustomMinutes(int n);

  /// Sleep timer: turn it off.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get sleepTurnOff;

  /// Sleep timer: turn it off, with the time left, such as 14:32.
  ///
  /// In en, this message translates to:
  /// **'Turn off ({left} left)'**
  String sleepTurnOffLeft(String left);

  /// Sleep timer: the field for a typed time.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get sleepCustomField;

  /// Sleep timer: the limits of a typed time, also the message for a wrong one.
  ///
  /// In en, this message translates to:
  /// **'Enter {min} to {max} minutes'**
  String sleepInvalid(int min, int max);

  /// Sleep timer: the button under the field, before a valid time.
  ///
  /// In en, this message translates to:
  /// **'Set timer'**
  String get sleepSet;

  /// Sleep timer: the button under the field.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Set 1 minute} other{Set {n} minutes}}'**
  String sleepSetMinutes(int n);

  /// Screen reader: the button with no timer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer, off'**
  String get sleepOffLabel;

  /// Screen reader: the button, set to the end of the section.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer, end of section'**
  String get sleepSectionLabel;

  /// Screen reader: the button with the time left.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Sleep timer, 1 minute left} other{Sleep timer, {n} minutes left}}'**
  String sleepLeftLabel(int n);

  /// Screen reader: the button in the last minute.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer, less than a minute left'**
  String get sleepLastMinuteLabel;

  /// Voices: the tag on a natural voice, made by Shravya (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get voicesNatural;

  /// Voices: a natural voice's tag (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get voicesFemale;

  /// Voices: a natural voice's tag (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get voicesMale;

  /// Voices: whose natural voice it is (ST-29 spec 4.6).
  ///
  /// In en, this message translates to:
  /// **'Voice by {who}'**
  String voicesBy(String who);

  /// Voices: the tag on a natural voice whose pack isn't on the phone (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Voice pack needed'**
  String get voicesPackNeeded;

  /// Voices: the voice pack card's title (ST-29 spec 4.2).
  ///
  /// In en, this message translates to:
  /// **'Natural voices for {languages}'**
  String packOffer(String languages);

  /// Voices: the voice pack card's line (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Made on this phone, for a more natural sound. Download once, then they work offline.'**
  String get packOfferLine;

  /// Voices: the button that downloads a voice pack (ST-29 spec 4.2).
  ///
  /// In en, this message translates to:
  /// **'Get the voice pack ({size} MB)'**
  String packGet(int size);

  /// Screen reader: a natural voice whose pack isn't on the phone (ST-29).
  ///
  /// In en, this message translates to:
  /// **'{name}, {language}, natural voice. Get the voice pack, {size} MB'**
  String packGetVoiceHint(String name, String language, int size);

  /// Voices: a voice pack's download progress (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Downloading: {done} of {size} MB'**
  String packDownloading(int done, int size);

  /// Voices: stops a voice pack download (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get packCancel;

  /// Screen reader: the Cancel button (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Cancel the voice pack download'**
  String get packCancelHint;

  /// Voices: starts a stopped voice pack download again (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get packTryAgain;

  /// Voices: a voice pack download failed (ST-29 spec 7).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get the voice pack. Try again. It goes on from where it stopped.'**
  String get packErrorNetwork;

  /// Voices: not enough free space for a voice pack (ST-29 spec 4.2).
  ///
  /// In en, this message translates to:
  /// **'This voice pack needs {size} MB. Free up some space and try again.'**
  String packErrorSpace(int size);

  /// Voices: a voice pack file didn't match its checksum (ST-29).
  ///
  /// In en, this message translates to:
  /// **'The voice pack is damaged. Get it again.'**
  String get packErrorDamaged;

  /// Screen reader: said when a voice pack download ends (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Voice pack ready'**
  String get packReady;

  /// Settings: the voice packs section's label (ST-29 spec 4.2).
  ///
  /// In en, this message translates to:
  /// **'Voice packs'**
  String get voicePacksSection;

  /// Settings: no voice packs downloaded (ST-29).
  ///
  /// In en, this message translates to:
  /// **'No voice packs on this phone. Natural voices are offered in Voices.'**
  String get voicePacksNone;

  /// Settings: one downloaded voice pack (ST-29).
  ///
  /// In en, this message translates to:
  /// **'{languages}: {size} MB'**
  String voicePackRow(String languages, int size);

  /// Settings: removes a voice pack (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get voicePackRemove;

  /// Screen reader: the Remove button (ST-29).
  ///
  /// In en, this message translates to:
  /// **'Remove the voice pack for {languages}. Frees {size} MB'**
  String voicePackRemoveHint(String languages, int size);

  /// Reading: a natural voice failed; the phone's voice goes on (ST-29 spec 7).
  ///
  /// In en, this message translates to:
  /// **'The natural voice stopped. Reading with the phone\'s voice.'**
  String get readingNaturalStopped;

  /// Reading: a natural voice is made slower than it plays at this speed (ST-29 spec 4.3).
  ///
  /// In en, this message translates to:
  /// **'This voice can\'t keep up at {speed} on this phone. {works} works.'**
  String readingNaturalSlow(String speed, String works);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
