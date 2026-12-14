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
  String get homeCardLine => 'Pick a file, choose a voice, listen.';

  @override
  String get libraryTitle => 'Library';

  @override
  String get voicesTitle => 'Voices';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get privacySection => 'Privacy';

  @override
  String get privacyLine =>
      'Your documents stay on this phone. Shravya has no account and never sends your documents.';

  @override
  String get privacyPolicyRow => 'Privacy policy';

  @override
  String get privacyPolicyRowHint => 'Privacy policy, opens the policy';

  @override
  String get privacyPolicyTitle => 'Privacy policy';

  @override
  String privacyEffective(String date) {
    return 'Effective $date';
  }

  @override
  String get privacyLinkLabel => 'Also at:';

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

  @override
  String get errorPdfEncryptedTitle => 'Protected file';

  @override
  String get errorPdfEncryptedWhat => 'This file is locked with a password.';

  @override
  String get errorPdfEncryptedTodo =>
      'Open it in another app, remove the password, and try again.';

  @override
  String get errorDocxEncryptedTitle => 'Protected file';

  @override
  String get errorDocxEncryptedWhat => 'This file is locked with a password.';

  @override
  String get errorDocxEncryptedTodo =>
      'Open it in another app, remove the password, and try again.';

  @override
  String get errorPdfCorruptedTitle => 'Can\'t open this file';

  @override
  String get errorPdfCorruptedWhat => 'This file seems damaged or incomplete.';

  @override
  String get errorPdfCorruptedTodo =>
      'Try downloading it again, or open it in another app and save a new copy.';

  @override
  String get errorDocxCorruptedTitle => 'Can\'t open this file';

  @override
  String get errorDocxCorruptedWhat => 'This file seems damaged or incomplete.';

  @override
  String get errorDocxCorruptedTodo =>
      'Try downloading it again, or open it in another app and save a new copy.';

  @override
  String get errorPdfTooLargeTitle => 'File too large';

  @override
  String get errorPdfTooLargeWhat =>
      'This file is too large. The limit is 50 MB and 2,000 pages.';

  @override
  String get errorDocxTooLargeTitle => 'File too large';

  @override
  String get errorDocxTooLargeWhat =>
      'This file is too large. The limit is 50 MB and 2,000 pages.';

  @override
  String get errorTxtTooLargeTitle => 'File too large';

  @override
  String get errorTxtTooLargeWhat =>
      'This file is too large. The limit is 50 MB and 2,000 pages.';

  @override
  String get errorPdfUnsupportedTitle => 'Can\'t read this PDF';

  @override
  String get errorPdfUnsupportedWhat =>
      'This kind of PDF isn\'t supported yet.';

  @override
  String get errorPdfUnsupportedTodo =>
      'If you can, save it again as a normal PDF.';

  @override
  String get errorDocxUnsupportedTitle => 'Can\'t read this Word file';

  @override
  String get errorDocxUnsupportedWhat =>
      'This kind of Word file isn\'t supported yet.';

  @override
  String get errorDocxUnsupportedTodo =>
      'Open it in Word or Google Docs and save it again as .docx.';

  @override
  String get errorDocxLegacyDocTitle => 'Old Word format';

  @override
  String get errorDocxLegacyDocWhat => 'This is an older Word file (.doc).';

  @override
  String get errorDocxLegacyDocTodo =>
      'Open it in Word or Google Docs and save it as .docx.';

  @override
  String get errorTxtUnsupportedTitle => 'Not a text file';

  @override
  String get errorTxtUnsupportedWhat =>
      'This file doesn\'t contain plain text.';

  @override
  String get errorTxtEncodingTitle => 'Can\'t read the characters';

  @override
  String get errorTxtEncodingWhat =>
      'The characters in this file couldn\'t be read.';

  @override
  String get errorTxtEncodingTodo => 'Save it again as UTF-8 text.';

  @override
  String get errorExtractInternalTitle => 'Something went wrong';

  @override
  String get errorExtractInternalWhat => 'The app couldn\'t read this file.';

  @override
  String get errorExtractInternalTodo =>
      'Please try again. If it keeps happening, report it.';

  @override
  String get verdictEmptyTitle => 'Nothing to read';

  @override
  String get verdictEmptyWhat => 'This document has no text.';

  @override
  String get verdictUnreadableTextTitle => 'Can\'t read the text';

  @override
  String get verdictUnreadableTextWhat =>
      'The text in this PDF is stored in a way that can\'t be read.';

  @override
  String get verdictUnreadableTextTodo => 'Try another copy of the document.';

  @override
  String get importNotSupportedTitle => 'Not a supported file';

  @override
  String get importNotSupportedWhat =>
      'This file isn\'t a PDF, Word or text file.';

  @override
  String get importCantOpenTitle => 'Can\'t open this file';

  @override
  String get importCantOpenWhat => 'The app couldn\'t open this file.';

  @override
  String get importCantOpenTodo => 'Try choosing it again.';

  @override
  String get importNoSpaceTitle => 'Not enough space';

  @override
  String get importNoSpaceWhat => 'Your phone is out of space.';

  @override
  String get importNoSpaceTodo => 'Free some up and try again.';

  @override
  String get importOldOrLockedWordTitle => 'Old or protected Word file';

  @override
  String get importOldOrLockedWordWhat =>
      'This file is an older Word file (.doc) or is locked with a password.';

  @override
  String get importOldOrLockedWordTodo =>
      'Open it in Word or Google Docs, remove any password, and save it as .docx.';

  @override
  String get verdictScannedTitle => 'Scanned document';

  @override
  String get verdictScannedWhat =>
      'This looks like a scanned document or pictures of pages. Reading text from pictures isn\'t supported yet.';

  @override
  String verdictScannedTodo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'You can listen to the $_temp0 that have text.';
  }

  @override
  String get verdictReadablePicturePagesTitle => 'Some pages are pictures';

  @override
  String verdictReadablePicturePagesWhatOne(int a) {
    return 'Page $a has no text to read.';
  }

  @override
  String verdictReadablePicturePagesWhatTwo(int a, int b) {
    return 'Pages $a and $b have no text to read.';
  }

  @override
  String verdictReadablePicturePagesWhatThree(int a, int b, int c) {
    return 'Pages $a, $b and $c have no text to read.';
  }

  @override
  String verdictReadablePicturePagesWhatMore(int a, int b, int c, int more) {
    return 'Pages $a, $b, $c and $more more have no text to read.';
  }

  @override
  String verdictReadablePicturePagesTodo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They will be skipped.',
      one: 'It will be skipped.',
    );
    return '$_temp0';
  }

  @override
  String get homeChipPdf => 'PDF';

  @override
  String get homeChipDocx => 'DOCX';

  @override
  String get homeChipTxt => 'TXT';

  @override
  String homeChipLimit(int mb) {
    return 'up to $mb MB';
  }

  @override
  String homeFormatsLabel(int mb) {
    return 'PDF, DOCX or TXT, up to $mb MB';
  }

  @override
  String get chooseFileButton => 'Choose a file';

  @override
  String get chooseFileLabel => 'Choose a PDF, Word or text file';

  @override
  String get pasteTextButton => 'Paste text';

  @override
  String get pasteTextLabel => 'Paste text to listen to';

  @override
  String get importTitle => 'Your document';

  @override
  String get docTypePdf => 'PDF';

  @override
  String get docTypeDocx => 'Word document';

  @override
  String get docTypeTxt => 'Text file';

  @override
  String sizeKb(String size) {
    return '$size KB';
  }

  @override
  String sizeMb(String size) {
    return '$size MB';
  }

  @override
  String fileDetails(String size, String type) {
    return '$size · $type';
  }

  @override
  String fileCardLabel(String name, String size, String type) {
    return '$name, $size, $type';
  }

  @override
  String get checkedLine => 'The file looks fine. Tap Continue to read it.';

  @override
  String get importPreparing => 'Preparing document...';

  @override
  String importReadingPage(int page, int count) {
    return 'Reading page $page of $count';
  }

  @override
  String get importReadingText => 'Reading...';

  @override
  String importReadingPercent(int percent) {
    return 'Reading, $percent percent';
  }

  @override
  String get importReady => 'Your document is ready.';

  @override
  String get importOpen => 'Open';

  @override
  String get importCancelled => 'Reading cancelled.';

  @override
  String get importReadAgain => 'Read again';

  @override
  String importFailedAway(String name) {
    return 'Couldn\'t read $name.';
  }

  @override
  String get importSeeWhy => 'See why';

  @override
  String get importTryAgain => 'Try again';

  @override
  String get removeButton => 'Remove';

  @override
  String get continueButton => 'Continue';

  @override
  String get cancelButton => 'Cancel';

  @override
  String get chooseAnotherButton => 'Choose another file';

  @override
  String listenTextPagesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Listen to the $_temp0 with text';
  }

  @override
  String get pasteTitle => 'Paste text';

  @override
  String get pasteFieldLabel => 'Text to listen to';

  @override
  String get pasteHint => 'Paste or type the text you want to listen to.';

  @override
  String get pasteButton => 'Paste';

  @override
  String get pasteNothing => 'There is no text to paste.';

  @override
  String get pastedDefaultTitle => 'Pasted text';

  @override
  String get openingLine => 'Opening file...';

  @override
  String get doneButton => 'Done';

  @override
  String previewPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String previewPagesApprox(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'about $count pages',
      one: 'about 1 page',
    );
    return '$_temp0';
  }

  @override
  String previewPagesVirtual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count virtual pages',
      one: '1 virtual page',
    );
    return '$_temp0';
  }

  @override
  String previewSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
    );
    return '$_temp0';
  }

  @override
  String get listenLessThanMinute => 'less than 1 min';

  @override
  String listenMinutes(int minutes) {
    return 'approx. $minutes min';
  }

  @override
  String listenHours(int hours) {
    return 'approx. $hours h';
  }

  @override
  String listenHoursMinutes(int hours, int minutes) {
    return 'approx. $hours h $minutes min';
  }

  @override
  String previewPage(int page) {
    return 'Page $page';
  }

  @override
  String previewPagePrinted(int page, String label) {
    return 'Page $page (printed $label)';
  }

  @override
  String previewPageApprox(int page) {
    return 'Page $page (approx.)';
  }

  @override
  String previewPageVirtual(int page) {
    return 'Virtual page $page';
  }

  @override
  String get previewRoleHeader => 'Header';

  @override
  String get previewRoleFooter => 'Footer';

  @override
  String get previewRolePageNumber => 'Page number';

  @override
  String get previewRoleReference => 'Reference';

  @override
  String previewSkippedLabel(String role) {
    return '$role, skipped';
  }

  @override
  String get previewShowSkipped => 'Show skipped text';

  @override
  String get previewNoText => 'No text on this page';

  @override
  String get previewBroken => 'This part couldn\'t be shown';

  @override
  String previewLoading(int page) {
    return 'Loading page $page';
  }

  @override
  String previewStartsAtPage(int page) {
    return 'Starts at page $page';
  }

  @override
  String get previewStartsAtBeginning => 'Starts at the beginning';

  @override
  String get previewStartsHere => 'Starts here';

  @override
  String get previewStartHere => 'Start listening from here';

  @override
  String get previewChooseStartHint => 'choose where listening starts';

  @override
  String get previewBack => 'Back to Home';

  @override
  String get startFromTitle => 'Start from';

  @override
  String get startFromSectionTab => 'Section';

  @override
  String get startFromPageTab => 'Page';

  @override
  String startFromSectionPage(int page) {
    return 'p. $page';
  }

  @override
  String startFromSectionRowLabel(String title, int page) {
    return '$title, page $page';
  }

  @override
  String startFromAllSections(int count) {
    return 'All sections ($count)';
  }

  @override
  String get startFromAllSectionsTitle => 'All sections';

  @override
  String get startFromNoSections =>
      'No sections were found in this document. Choose a page instead.';

  @override
  String get startFromStartAtPage => 'Start at page';

  @override
  String startFromRangePdf(int count) {
    return 'Page 1 to $count';
  }

  @override
  String startFromRangeApprox(int count) {
    return 'Page 1 to $count (approx.)';
  }

  @override
  String startFromRangeVirtual(int count) {
    return 'Virtual page 1 to $count';
  }

  @override
  String startFromPdfPage(int page) {
    return 'PDF page $page';
  }

  @override
  String startFromPdfPagePrinted(int page, String label) {
    return 'PDF page $page (printed $label)';
  }

  @override
  String startFromHintIn(String section, String page) {
    return 'In $section · $page';
  }

  @override
  String startFromPageInvalid(int count) {
    return 'Enter a page from 1 to $count';
  }

  @override
  String startFromEndInvalid(int start, int count) {
    return 'Enter an end page from $start to $count';
  }

  @override
  String get startFromOnlySection => 'Play only this section, then stop';

  @override
  String get startFromStopAtPage => 'Stop at page';

  @override
  String get startFromEndPage => 'End page';

  @override
  String startFromButtonSection(String section) {
    return 'Start from $section';
  }

  @override
  String startFromButtonSectionOnly(String section) {
    return 'Play $section only';
  }

  @override
  String startFromButtonPage(int page) {
    return 'Start from page $page';
  }

  @override
  String startFromButtonRange(int start, int end) {
    return 'Play pages $start to $end';
  }

  @override
  String get startFromButtonInvalid => 'Enter a valid page';

  @override
  String startFromSkippedPage(int page, int start) {
    return 'Page $page has no text to read. Starts at page $start.';
  }

  @override
  String startFromSkippedPages(int first, int last, int start) {
    return 'Pages $first to $last have no text to read. Starts at page $start.';
  }

  @override
  String startFromNoTextFrom(int page) {
    return 'No text to read from page $page on.';
  }

  @override
  String get startFromNothing => 'Nothing to read in this part.';

  @override
  String previewStartsAtSection(String section, int page) {
    return 'Starts at $section (page $page)';
  }

  @override
  String previewPlaysSection(String section, int start, int end) {
    return 'Plays $section only (pages $start to $end)';
  }

  @override
  String previewPlaysSectionPage(String section, int page) {
    return 'Plays $section only (page $page)';
  }

  @override
  String previewPlaysPages(int start, int end) {
    return 'Plays pages $start to $end';
  }

  @override
  String previewPlaysPage(int page) {
    return 'Plays page $page only';
  }

  @override
  String get previewEndsHere => 'Ends here';

  @override
  String get previewStartFromBeginning => 'Start from the beginning';

  @override
  String get voicesAllLanguages => 'All languages';

  @override
  String voicesLanguageCount(String language, int count) {
    return '$language · $count';
  }

  @override
  String voicesNumbered(String language, int number) {
    return '$language voice $number';
  }

  @override
  String voicesNameNumbered(String name, int number) {
    return '$name $number';
  }

  @override
  String get voicesHighQuality => 'High quality';

  @override
  String get voicesStandardQuality => 'Standard';

  @override
  String get voicesNeedsInternet => 'Needs internet';

  @override
  String get voicesDefaultTag => 'Default';

  @override
  String get voicesThisDocumentTag => 'This document';

  @override
  String voicesHear(String name) {
    return 'Hear $name';
  }

  @override
  String voicesStop(String name) {
    return 'Stop $name';
  }

  @override
  String voicesNowDefault(String name) {
    return '$name is now your default voice';
  }

  @override
  String get voicesLoading => 'Loading voices…';

  @override
  String get voicesNone => 'No voices were found on this phone.';

  @override
  String get voicesGetAny => 'Get voices';

  @override
  String get voicesIosDirections =>
      'Add voices in Settings, Accessibility, Spoken Content, Voices.';

  @override
  String get voicesMoreQuestion => 'Don\'t see your language?';

  @override
  String get voicesGetMore => 'Get more voices';

  @override
  String get voicesGetMoreHint =>
      'Get more voices, opens your phone\'s speech settings';

  @override
  String get voicesMoreIos =>
      'Don\'t see your language? Add voices in Settings, Accessibility, Spoken Content, Voices.';

  @override
  String voicesMissing(String old, String instead) {
    return '$old is no longer on this phone. Shravya will use $instead instead.';
  }

  @override
  String get voicesChooseAnother => 'Choose another';

  @override
  String get voicesSampleFailed => 'Couldn\'t play the sample.';

  @override
  String get voicesSampleNetwork =>
      'Needs internet. Try again when you\'re online.';

  @override
  String get voicesSampleEnglish =>
      'Hello. This is how your documents will sound.';

  @override
  String get voicesSampleHindi => 'नमस्ते। आपके दस्तावेज़ ऐसे सुनाई देंगे।';

  @override
  String previewVoiceLine(String name, String language) {
    return '$name · $language';
  }

  @override
  String get previewVoiceChange => 'Change';

  @override
  String previewVoiceChangeLabel(String name) {
    return 'Change the voice for this document, now $name';
  }

  @override
  String previewGetLanguageVoice(String language) {
    return 'Get a $language voice';
  }

  @override
  String previewNoLanguageVoice(String language) {
    return 'No $language voice on this phone.';
  }

  @override
  String get documentVoiceTitle => 'Voice for this document';

  @override
  String get readingPlay => 'Play';

  @override
  String readingPlaySectionOnly(String section) {
    return 'Play $section only';
  }

  @override
  String readingPlayPages(int start, int end) {
    return 'Play pages $start to $end';
  }

  @override
  String readingPlayPage(int page) {
    return 'Play page $page only';
  }

  @override
  String get readingPlayAgain => 'Play again';

  @override
  String get readingPause => 'Pause';

  @override
  String get readingResume => 'Resume';

  @override
  String get readingStop => 'Stop';

  @override
  String get readingPauseLabel => 'Pause reading';

  @override
  String get readingResumeLabel => 'Resume reading';

  @override
  String get readingStopLabel => 'Stop reading';

  @override
  String get readingStarting => 'Starting…';

  @override
  String readingSpeedLabel(String speed) {
    return 'Speed, $speed';
  }

  @override
  String readingPageOf(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String readingPageOfApprox(int page, int count) {
    return 'Page $page of about $count';
  }

  @override
  String readingPageOfVirtual(int page, int count) {
    return 'Virtual page $page of $count';
  }

  @override
  String readingWhere(String page, String section) {
    return '$page · $section';
  }

  @override
  String get readingFinished => 'Finished.';

  @override
  String readingFinishedSection(String section) {
    return 'Finished $section.';
  }

  @override
  String readingFinishedPages(int start, int end) {
    return 'Finished pages $start to $end.';
  }

  @override
  String readingFinishedPage(int page) {
    return 'Finished page $page.';
  }

  @override
  String readingSkippedPage(int page) {
    return 'Page $page has no text. Skipped.';
  }

  @override
  String readingSkippedPages(int first, int last) {
    return 'Pages $first to $last have no text. Skipped.';
  }

  @override
  String get readingFailed => 'Reading stopped. Try again.';

  @override
  String get readingBackToText => 'Back to where it\'s reading';

  @override
  String previewVoiceSpeed(String line, String speed) {
    return '$line · $speed';
  }

  @override
  String get playerMinimise => 'Minimise player';

  @override
  String get playerViewGroup => 'Display mode';

  @override
  String get playerViewText => 'Text';

  @override
  String get playerViewWave => 'Wave';

  @override
  String get playerMore => 'More options';

  @override
  String playerReadBy(String voice) {
    return 'Read by $voice';
  }

  @override
  String playerSectionOf(int n, int count) {
    return 'Section $n of $count';
  }

  @override
  String playerTitleLine(String title, String page) {
    return '$title · $page';
  }

  @override
  String playerPage(int page) {
    return 'Page $page';
  }

  @override
  String playerSectionEnds(int page) {
    return 'Section ends p. $page';
  }

  @override
  String playerRangeEnds(int page) {
    return 'Ends p. $page';
  }

  @override
  String get playerPreviousSection => 'Previous section';

  @override
  String get playerNextSection => 'Next section';

  @override
  String playerBack(int seconds) {
    return 'Back $seconds seconds';
  }

  @override
  String playerForward(int seconds) {
    return 'Forward $seconds seconds';
  }

  @override
  String get playerOpen => 'Open player';

  @override
  String get mediaChannel => 'Reading';

  @override
  String mediaLine(String section, int page, int count) {
    return '$section · Page $page of $count';
  }

  @override
  String mediaLinePage(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get goToButton => 'Go to';

  @override
  String get goToTitle => 'Go to';

  @override
  String get goToPageLabel => 'Go to page';

  @override
  String goToPageButton(int page) {
    return 'Go to page $page';
  }

  @override
  String get goToNow => 'Now';

  @override
  String goToSectionRowNow(String row) {
    return '$row, now playing';
  }

  @override
  String goToJumpedFrom(int page) {
    return 'Jumped from page $page';
  }

  @override
  String get goToReturn => 'Return to where you were';

  @override
  String resumePlaceMoved(int page) {
    return 'Your place moved to page $page.';
  }

  @override
  String get continueTitle => 'Continue listening';

  @override
  String continuePlace(String section, String page) {
    return '$section · $page';
  }

  @override
  String get continueFinished => 'Finished';

  @override
  String continueVoice(String voice, String language, String speed) {
    return 'Voice: $voice · $language · $speed';
  }

  @override
  String continueVoiceShort(String voice, String speed) {
    return 'Voice: $voice · $speed';
  }

  @override
  String get continueResume => 'Resume playback';

  @override
  String get continuePause => 'Pause playback';

  @override
  String continueCardLabel(String title, String place, String voice) {
    return '$title, $place, voice $voice. Opens the text.';
  }

  @override
  String continueCardLabelNoVoice(String title, String place) {
    return '$title, $place. Opens the text.';
  }

  @override
  String get librarySortPlayed => 'Recently played';

  @override
  String get librarySortAdded => 'Recently added';

  @override
  String librarySortLabel(String sort) {
    return 'Sort: $sort';
  }

  @override
  String get librarySearchHint => 'Search your documents';

  @override
  String get librarySearchLabel => 'Search library';

  @override
  String get librarySearchClear => 'Clear search';

  @override
  String get libraryFilterAll => 'All';

  @override
  String get libraryFilterProcessing => 'Processing';

  @override
  String get libraryFilterCompleted => 'Completed';

  @override
  String get libraryFilterFavorites => 'Favorites';

  @override
  String get libraryEmpty => 'Your documents will appear here';

  @override
  String get libraryEmptyButton => 'Choose a file';

  @override
  String get libraryNoMatch => 'No documents match';

  @override
  String get libraryShowAll => 'Show all';

  @override
  String get libraryOpen => 'Open';

  @override
  String libraryReadingLabel(String name, String status) {
    return '$name, $status, opens the import.';
  }

  @override
  String libraryStorage(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0 · $size on this phone';
  }

  @override
  String get libraryCantOpen => 'This document can\'t be opened. Delete it?';

  @override
  String get libraryDeleteButton => 'Delete';

  @override
  String libraryPagesPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String libraryPagesApprox(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'about $_temp0';
  }

  @override
  String libraryPagesVirtual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count virtual pages',
      one: '1 virtual page',
    );
    return '$_temp0';
  }

  @override
  String libraryNotStartedLine(String pages) {
    return 'Not started · $pages';
  }

  @override
  String libraryPlacePdf(String section, int page, int count) {
    return '$section, page $page of $count';
  }

  @override
  String libraryPlaceApprox(String section, int page, int count) {
    return '$section, page $page of about $count';
  }

  @override
  String libraryPlaceVirtual(String section, int page, int count) {
    return '$section, virtual page $page of $count';
  }

  @override
  String libraryScopeSection(String section) {
    return '$section only';
  }

  @override
  String libraryScopePages(int start, int end) {
    return 'Pages $start to $end only';
  }

  @override
  String libraryScopePage(int page) {
    return 'Page $page only';
  }

  @override
  String libraryWithVoice(String line, String voice) {
    return '$line · $voice';
  }

  @override
  String get libraryNotStarted => 'Not started';

  @override
  String get libraryCompleted => 'Completed';

  @override
  String libraryResumeFrom(String section) {
    return 'Resume from $section';
  }

  @override
  String libraryResumeFromPage(int page) {
    return 'Resume from page $page';
  }

  @override
  String libraryAdded(String date) {
    return 'Added $date';
  }

  @override
  String get libraryAddedToday => 'Added today';

  @override
  String get libraryAddedYesterday => 'Added yesterday';

  @override
  String libraryAddedSpoken(String date) {
    return 'added $date';
  }

  @override
  String get libraryAddedTodaySpoken => 'added today';

  @override
  String get libraryAddedYesterdaySpoken => 'added yesterday';

  @override
  String libraryVoiceSpoken(String voice) {
    return 'voice $voice';
  }

  @override
  String get libraryFavouriteSpoken => 'favourite';

  @override
  String get libraryOpenSpoken => 'open';

  @override
  String get libraryCardHint => 'Opens the text.';

  @override
  String libraryMore(String title) {
    return 'More options for $title';
  }

  @override
  String get libraryMenuRename => 'Rename';

  @override
  String get libraryRenameTitle => 'Rename';

  @override
  String get libraryRenameField => 'Name';

  @override
  String get libraryRenameSave => 'Save';

  @override
  String get libraryRenameEmpty => 'Enter a name';

  @override
  String get librarySaveFailed => 'Couldn\'t save the change.';

  @override
  String get libraryMenuFavouriteAdd => 'Add to favourites';

  @override
  String get libraryMenuFavouriteRemove => 'Remove from favourites';

  @override
  String get libraryMenuDelete => 'Delete';

  @override
  String get libraryFavouriteAdded => 'Added to favourites';

  @override
  String get libraryFavouriteRemoved => 'Removed from favourites';

  @override
  String libraryDeleteTitle(String title) {
    return 'Delete \"$title\"?';
  }

  @override
  String get libraryDeleteBody =>
      'Its text, its place and its settings are removed from this phone.';

  @override
  String get libraryMenuResumeFrom => 'Resume from…';

  @override
  String get libraryResumeTitle => 'Resume from';

  @override
  String libraryResumeLastSection(String section, int page) {
    return 'Last position: $section, page $page';
  }

  @override
  String libraryResumeLastPage(int page) {
    return 'Last position: page $page';
  }

  @override
  String libraryResumeStart(int page) {
    return 'Start: page $page';
  }

  @override
  String get libraryResumeAgain => 'From the start';

  @override
  String get sleepButton => 'Sleep';

  @override
  String get sleepSectionShort => 'Section';

  @override
  String get sleepTitle => 'Sleep timer';

  @override
  String sleepMinutes(int n) {
    return '$n minutes';
  }

  @override
  String get sleepEndOfSection => 'End of section';

  @override
  String get sleepCustom => 'Custom';

  @override
  String sleepCustomMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Custom: $n minutes',
      one: 'Custom: 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get sleepTurnOff => 'Turn off';

  @override
  String sleepTurnOffLeft(String left) {
    return 'Turn off ($left left)';
  }

  @override
  String get sleepCustomField => 'Minutes';

  @override
  String sleepInvalid(int min, int max) {
    return 'Enter $min to $max minutes';
  }

  @override
  String get sleepSet => 'Set timer';

  @override
  String sleepSetMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Set $n minutes',
      one: 'Set 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get sleepOffLabel => 'Sleep timer, off';

  @override
  String get sleepSectionLabel => 'Sleep timer, end of section';

  @override
  String sleepLeftLabel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Sleep timer, $n minutes left',
      one: 'Sleep timer, 1 minute left',
    );
    return '$_temp0';
  }

  @override
  String get sleepLastMinuteLabel => 'Sleep timer, less than a minute left';

  @override
  String get voicesNatural => 'Natural';

  @override
  String get voicesFemale => 'Female';

  @override
  String get voicesMale => 'Male';

  @override
  String voicesBy(String who) {
    return 'Voice by $who';
  }

  @override
  String get voicesPackNeeded => 'Voice pack needed';

  @override
  String packOffer(String languages) {
    return 'Natural voices for $languages';
  }

  @override
  String get packOfferLine =>
      'Made on this phone, for a more natural sound. Download once, then they work offline.';

  @override
  String packGet(int size) {
    return 'Get the voice pack ($size MB)';
  }

  @override
  String packGetVoiceHint(String name, String language, int size) {
    return '$name, $language, natural voice. Get the voice pack, $size MB';
  }

  @override
  String packDownloading(int done, int size) {
    return 'Downloading: $done of $size MB';
  }

  @override
  String get packCancel => 'Cancel';

  @override
  String get packCancelHint => 'Cancel the voice pack download';

  @override
  String get packTryAgain => 'Try again';

  @override
  String get packErrorNetwork =>
      'Couldn\'t get the voice pack. Try again. It goes on from where it stopped.';

  @override
  String packErrorSpace(int size) {
    return 'This voice pack needs $size MB. Free up some space and try again.';
  }

  @override
  String get packErrorDamaged => 'The voice pack is damaged. Get it again.';

  @override
  String get packReady => 'Voice pack ready';

  @override
  String get voicePacksSection => 'Voice packs';

  @override
  String get voicePacksNone =>
      'No voice packs on this phone. Natural voices are offered in Voices.';

  @override
  String voicePackRow(String languages, int size) {
    return '$languages: $size MB';
  }

  @override
  String get voicePackRemove => 'Remove';

  @override
  String voicePackRemoveHint(String languages, int size) {
    return 'Remove the voice pack for $languages. Frees $size MB';
  }

  @override
  String get readingNaturalStopped =>
      'The natural voice stopped. Reading with the phone\'s voice.';

  @override
  String readingNaturalSlow(String speed, String works) {
    return 'This voice can\'t keep up at $speed on this phone. $works works.';
  }
}
