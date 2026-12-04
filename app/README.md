# Shravya app

The Flutter app for Android and iOS. ST-08 built the frame: 4 tabs (Home,
Library, Voices, Settings), the design tokens, and the Light / Dark / System
theme choice. ST-09 added document import: pick a PDF, Word or text file (or
paste text), check it, and read it into a document map. ST-10 added the text
preview, and ST-11 the "Start from" card. Later stories fill in the other
tabs.

Spec, plan and tasks: [ST-08](../specs/ST-08-app-shell/spec.md),
[ST-09](../specs/ST-09-document-import/spec.md),
[ST-10](../specs/ST-10-text-preview/spec.md),
[ST-11](../specs/ST-11-start-scope/spec.md).

## Run and test

```
flutter pub get
flutter run                  # on a connected phone
flutter test                 # all tests; goldens are skipped off Linux
flutter build apk --release
```

The golden screenshots (`test/goldens/`) are made on Linux only. To make new
ones, start the `app` workflow by hand with **update-goldens**, download the
`goldens` artifact, check the images, and commit them.

The import test on a phone (ST-09 G3) copies three test files to the phone and
runs `integration_test/import_test.dart`. `flutter test` removes the app from
the phone when it ends.

```
tool/nord_import_test.sh <device>     # from app/, in Git Bash; adb devices gives the name
```

## Import (ST-09)

1. **Choose a file** opens the phone's picker (PDF, DOCX, TXT). The app asks
   for no storage permission.
2. **Quick checks** (`quickCheck`): size (50 MB, `ImportLimits`) and what the
   first bytes say. A refused file is not copied.
3. **Copy:** the file goes into the app's private folder,
   `<app support>/imports/<documentId>/source.<ext>`. Android's picker already
   copies it into the app's cache, so it is moved, not copied twice.
4. **Continue** reads it in a background isolate (one per format, kept while
   the app runs). The map and text chunks are written next to the copy:
   `manifest.json`, `chunks/0001.json` and on.
5. When reading ends, the **preview** opens (ST-10), or the ST-07 message
   is shown.

The import folder is deleted on Remove, Back (on the import screen or the
preview) and Choose another file.
Cancel deletes only what reading wrote. Leftover folders are deleted when the
app starts. Until the library (ST-18), nothing is kept after Back.

Messages come from `messageText()` (`lib/src/import/message_text.dart`). The
ST-07 messages are copied into the string file, and a test fails if they no
longer match the core package.

## Preview (ST-10)

The preview shows the text found, page by page, before listening.

- **Header:** title; pages (PDF "120 pages", DOCX "about 34 pages", TXT and
  pasted text "12 virtual pages"), sections, and the listening time. The time
  is the spoken words (body blocks only) at 150 words a minute
  (`lib/src/preview/listening_time.dart`). The words are counted while
  reading (`StoreSink.spokenWords`), so the preview never reads the whole
  document.
- **Text:** one list item per page (`super_sliver_list`, so far pages can be
  jumped to). `PreviewDocument` reads `chunks/NNNN.json` off the screen
  thread and keeps the last 4 chunks in memory. Blocks over 2,000 characters
  are drawn in pieces.
- **Skipped text** (header, footer, page number, reference) is shown muted
  and labelled. "Show skipped text" hides it; the paragraph at the top stays
  in place.
- **Start listening from here:** tap a body block, then choose. Since ST-11
  this is kept as a scope (below).
- **Back** drops the import and goes Home (until the library, ST-18).

Speed on a phone: `tool/nord_preview_speed.sh <device>` (profile mode).

## Start from (ST-11)

The "Start from" card sits in the preview header. It sets where listening
starts and, if wanted, where it stops.

- **Section tab:** the chosen section and the next ones (5 rows), and "All
  sections (N)" for the full list (`/home/preview/sections`). "Play only this
  section, then stop" plays one section.
- **Page tab:** "Start at page", with the page range and a hint (its section,
  and the printed page number when it differs). "Stop at page" adds an end
  page; until the user types one, it follows the end of the start page's
  section. A document without sections opens on this tab.
- **Checking:** the card builds an ST-01 scope and resolves it
  (`resolveScope`) 300 ms after typing stops. It shows where reading really
  starts (an empty page is skipped) or why there is nothing to read. The
  button is off until the scope resolves.
- **Keeping:** the button keeps the scope in `scope.json` in the import
  folder (a whole-document scope removes the file), and the text jumps to
  the start. The header line says what will play, for example "Plays pages
  4 to 5". "Start from the beginning" clears it. The last block to play has
  an "Ends here" tag.
- Tapping a paragraph ("Start listening from here") is a scope too, and
  replaces the card's choice. Until the player (ST-13), nothing plays.

Code: `lib/src/start_from/` (page input checks, section facts, the scope
file, the card's state and view, the full list).

## Where things are

| Path | What |
|---|---|
| `lib/src/theme/tokens.dart` | Every colour, font, size and corner. Change the look here only. |
| `lib/src/theme/app_theme.dart` | Light and Dark `ThemeData` built from the tokens; text style helpers. |
| `lib/src/theme/theme_choice.dart` | The theme choice, saved with `shared_preferences`. |
| `lib/src/router.dart`, `lib/src/shell/` | Tabs (go_router), bottom bar, back button. |
| `lib/src/preview/` | The preview (ST-10): document and chunk cache, start point, screen. |
| `lib/src/start_from/` | The "Start from" card (ST-11): state, view, full section list, `scope.json`. |
| `lib/l10n/app_en.arb` | All text the user sees. Run `flutter gen-l10n` after changing it. |
| `assets/fonts/` | Manrope, Inter, Noto Sans Devanagari (variable fonts, OFL). |
| `assets/icons/` | Bottom bar and Home card icons, from the mockups. |
| `lib/src/import/` | Import: picker, quick checks, store, reader, controller, screens. |
| `test/import/fixtures/` | A 1 KB locked PDF (password "secret") and the script that makes it. |

## Rules

- Screens never type a colour, font name or English sentence: a test
  (`no_literals_test.dart`) fails if they do. Use the tokens and the string file.
- Text styles use `shravyaStyle()` or `withWeight()`. The fonts are variable
  fonts, so the weight must also be set on the `wght` axis.
- State is held with Riverpod. Navigation uses go_router.

## Notes

- Android: `kotlin.incremental=false` in `android/gradle.properties`, because on
  the dev PC the project and the pub cache are on different drives.
- iOS is built only in CI (`app` workflow, **ios** input, by hand).
- On Windows, PDFium says a locked PDF is damaged: it keeps its error in the
  Windows "last error" value, which Dart resets. Phones and Linux show
  "Protected file". The PC test expects this.
- `app.yml` also runs when the extraction packages change.
