# Shravya app

The Flutter app for Android and iOS. ST-08 built the frame: 4 tabs (Home,
Library, Voices, Settings), the design tokens, and the Light / Dark / System
theme choice. ST-09 added document import: pick a PDF, Word or text file (or
paste text), check it, and read it into a document map. ST-10 added the text
preview, ST-11 the "Start from" card, ST-12 the Voices tab and a
voice for each document, ST-13 reading aloud from the preview, ST-14 the
player, ST-15 the background and lock screen, ST-16 Go to, ST-17
saving and resuming the place, ST-18 the Library, ST-19 the sleep
timer, ST-20 the reading progress, Cancel and Try again, ST-25 the
privacy policy and keeping documents out of backups, and ST-26 "Get more
voices". Later stories fill in the other tabs.

Spec, plan and tasks: [ST-08](../specs/ST-08-app-shell/spec.md),
[ST-09](../specs/ST-09-document-import/spec.md),
[ST-10](../specs/ST-10-text-preview/spec.md),
[ST-11](../specs/ST-11-start-scope/spec.md),
[ST-12](../specs/ST-12-voice-selection/spec.md),
[ST-13](../specs/ST-13-tts-playback/spec.md),
[ST-14](../specs/ST-14-player-screen/spec.md),
[ST-15](../specs/ST-15-background-playback/spec.md),
[ST-16](../specs/ST-16-go-to/spec.md),
[ST-17](../specs/ST-17-save-resume/spec.md),
[ST-18](../specs/ST-18-library/spec.md),
[ST-19](../specs/ST-19-sleep-timer/spec.md),
[ST-20](../specs/ST-20-processing-status/spec.md),
[ST-25](../specs/ST-25-privacy/spec.md),
[ST-26](../specs/ST-26-more-voices/spec.md).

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

The 200-item start (ST-18 F2) imports one PDF, copies its folder 199
times, and times a start: `tool/nord_library_speed.sh <device>` (profile
mode; it also removes the app).

The sleep timer with the screen locked (ST-19 D2), 5 times 2 minutes:
`tool/nord_sleep_test.sh <device>` (profile mode; it also removes the app).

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

**Status and errors (ST-20):**
- While reading: "Preparing document...", then "Reading page 12 of 120"
  and a bar (`reading_progress.dart`; "Reading..." for text files, whose
  page total is an estimate). The Library's Processing card shows the
  same. A screen reader hears only each quarter.
- **Cancel** gives "Reading cancelled." with **Read again** (reads the
  kept copy) and Remove.
- "Something went wrong" and "Not enough space" while reading offer **Try
  again**, which reads the kept copy with no new pick (`isWorthRetrying`).
  Other failures keep Choose another file.
- If reading ends while the person is on another tab, the shell shows
  "Your document is ready." with Open, or "Couldn't read [name]." with See
  why, and the person stays where they are.
- A new read waits for a cancelled one to stop, then clears old output.

A folder that is not Ready yet is deleted on Remove, Back on the import
screen, and Choose another file. Cancel deletes only what reading wrote.
A Ready folder is a library item (ST-18): a new import, Remove or Back
never deletes it. Unfinished folders are deleted when the app starts.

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
- **Back** just goes back. The document stays in the Library and stays
  open (ST-18).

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
  replaces the card's choice, and starts reading there (ST-13).

Code: `lib/src/start_from/` (page input checks, section facts, the scope
file, the card's state and view, the full list).

## Voices (ST-12)

The voices are the phone's own text-to-speech voices (`flutter_tts`).

- **List:** `VoiceEngine` gets the raw list; `rawVoicesFrom` keeps installed
  voices only, drops a `-network` voice when its `-local` twin is there, and
  drops the old "language" voices when a real voice has that locale.
  `nameVoices` gives each voice a name: its own readable name, or
  "English (India) voice 1" for code names (numbered per language, by id).
  The list reloads when the app comes back, so voices added in the phone's
  settings show up.
- **Voices tab:** language chips with counts (starting on the phone's
  language), a lazy list, a play button per row. Tapping a row makes it the
  default voice, saved with `shared_preferences` (key `default_voice`).
- **Sample:** a fixed sentence ("Hello. This is how your documents will
  sound.") in English, Hindi and ten more Indian languages
  (`nativeSamples`: Bengali, Gujarati, Kannada, Malayalam, Marathi, Odia,
  Punjabi, Tamil, Telugu, Urdu). Other languages say the open document's first
  sentence when it is in that language, or else the English one. One at
  a time; stops on leaving the screen or the tab, or when the app is hidden.
  A sample that has not started after 5 s, or fails, says so; a network
  error says "Needs internet".
- **Automatic choice** (`chooseVoice`): the default voice if it speaks the
  document's language; otherwise the best voice for that language (same
  region as the phone, offline, high quality, the phone's default; ties by
  id); otherwise the default, with "No Tamil voice on this phone."
- **Per document:** the preview shows the voice and "Change". The choice is
  kept in `voice.json` in the import folder; the default is not changed.
- **Missing voice:** a saved voice that is no longer on the phone is named,
  with the voice used instead and "Choose another".
- **Get more voices (ST-26):** the end of both voice lists says "Don't
  see your language?" with **Get more voices**; "No voices" has **Get
  voices**, and the preview **Get a Tamil voice**. On Android
  (`get_voices.dart`) they open the default engine's download screen
  (`INSTALL_TTS_DATA`, listed in the manifest's `<queries>`), else the
  speech settings. iOS gives directions instead of a button. A voice
  downloaded meanwhile shows when the app comes back.

On a phone: `tool/nord_voices_test.sh <device>` lists the real voices and
times the list and the samples. The Nord's list is kept as
`test/voices/fixtures/nord_voices.json`. The first sample of a voice is
slower (the phone loads the voice: 3.2 s for Hindi on the Nord); later
samples start in under 1 s.

## Reading (ST-13)

Reading uses the phone's own speech engine (`flutter_tts`), with the
document voice from ST-12.

- **Chunks** (`speech_chunk.dart`): the spoken text is cut into chunks of
  at most 400 characters, each ending at a sentence end (`.!?।`, not after
  common abbreviations), within one block. A long sentence is cut at a
  comma, semicolon or colon, else at a space. Each chunk knows its block,
  offsets, page and section.
- **Feed** (`chunk_feed.dart`): chunks are made as reading goes, one page
  at a time, from the preview's chunk files. The whole document is never in
  memory, so a 1,000-page document starts as fast as a short one. Pages with
  nothing to speak are passed with the next chunk, for the "skipped" note.
- **Controller** (`reading_controller.dart`, `readingProvider`): keeps 3
  chunks queued in the engine (Android queue mode `QUEUE_ADD`; iOS always
  queues), so there are no gaps. The position moves at each chunk, each
  sentence and each word the engine reports. Play starts at the kept scope
  (ST-11); Pause keeps the start of the sentence, and Resume says it again;
  Stop keeps the place, and the next Play goes on from there (changed in
  ST-17). `startFrom(Position)` is for later
  stories. A sample pauses reading, and reading stops a sample. Going to the
  background pauses.
- **Speed** (`speed.dart`): 0.5x to 2x in 7 steps, one for the whole app,
  kept with `shared_preferences` (key `reading_speed`). Android's rate is
  half the step; iOS uses its own table. A change while reading starts the
  sentence again at the new speed (only the last of quick changes counts).
- **The listening bar** (`listening_bar.dart`): pinned under the preview's
  text, at most 40% of the screen. Play (or "Play pages 4 to 5", "Play
  {section} only"), Pause / Resume, Stop, the speed menu, "Page X of N ·
  section", and a note for skipped pages, the end, or a failure. The text
  follows the block being read until the user scrolls; then "Back to where
  it's reading" shows. Leaving the preview (Back, another tab) stops reading.

On a phone: `tool/nord_reading_test.sh <device>` reads a 10-page document,
logs the gaps between chunks, times Play on a 10-page and a 1,000-page
document, and scrolls while reading. On the Nord: gaps up to 13 ms, Play to
speech about 250 ms (2 s the first time, while the voice loads).
`tool/nord_reading_probe.sh` is the early probe (20 queued chunks).

## Player (ST-14)

Play (and the bar's "where" line) opens the player, a full screen that
slides up over the tabs (`Routes.player`, on the root navigator). Minimise
or Back closes it; reading goes on.

- **Screen** (`player_screen.dart`): always dark (`playerTheme()`, colours
  in `PlayerColors`), whatever the app theme. Header: Minimise, the
  Text / Wave switch, and the More menu ("Read by …", "Stop reading").
  Then "Section X of Y", the section name, "Document · Page X of N", the
  page bar, the controls and the speed menu. With large text or a short
  screen, the screen scrolls.
- **Jumps** (`jumps.dart`, `text_walker.dart`, `player_actions.dart`):
  "15 seconds" is an amount of text: 15 characters a second times the
  speed (225 at 1x). Back and Forward land on a sentence start or a cut
  point from the ST-13 chunker, and always move at least one sentence.
  Previous section starts the section again after 3 seconds of it,
  otherwise goes to the section before. "Section only" and page ranges
  keep jumps inside them. Quick taps of one button add up to one jump.
  Paused, a jump only moves the place; playing, reading starts there.
- **Text view** (`text_panel.dart`): the blocks near the place, with the
  sentence being read highlighted. It follows the reading until the user
  scrolls.
- **Wave view** (`wave_panel.dart`): 21 bars and the sentence being read.
  The bars move only while reading, and never with reduced motion. Screen
  readers skip them.
- **The choice** (`player_view.dart`): Wave first; the choice is kept with
  `shared_preferences` (key `player_view`).

On a phone: `tool/nord_player_test.sh <device>` times frames with the wave
moving and with the text following, and measures where Back 15 and
Forward 15 land in seconds of speech. On the Nord: frames 13.4 ms build and
7.7 ms raster at most (95th percentile); the voice reads 15.7 characters a
second, so a 15-second jump moves about 17 seconds of speech.

## Background and lock screen (ST-15)

Reading goes on when the app is hidden or the screen is locked. The lock
screen, the notification and headset buttons control it. Reading itself is
still ST-13's; this part only joins it to the phone.

- **Media controls** (`background/media_controls.dart`): an `audio_service`
  handler. It shows the document title and "2. Market · Page 3 of 12", with
  Back 15, Play or Pause, Forward 15 and Stop. Next and previous (the
  headset's two and three presses) are 15 seconds too. On Android it runs a
  media playback service while reading, which keeps the app alive. If the
  service can't start, the app runs without it and reading pauses when
  hidden, as before.
- **The bridge** (`background/media_bridge.dart`): watches reading and tells
  the phone what to show, only when the page, section or play state changes.
  Each button makes the same call as the player.
- **Interruptions** (`background/audio_focus.dart`, `interruptions.dart`):
  `audio_session` asks for the sound before reading. A call or an alarm
  pauses reading, and it goes on after. Another app's music, or unplugged
  headphones, pause it for good. Pausing or stopping by hand during a call
  wins. Short sounds pause reading rather than play under it.
- **The silent sound** (`background/silence.dart`): while reading plays,
  `just_audio` plays one second of silence on repeat. Android sends headset
  keys to the app that last played sound itself, and the speech engine plays
  from its own app; without this, the keys went to another app.
- **iOS:** the `audio` background mode, and speech set to the app's audio
  session. Not tried on an iPhone (no Mac or iPhone here).

On a phone: `tool/nord_background_test.sh <device> [other] [locked]` reads a
long document with Settings in front (10 minutes) and the screen off (30
minutes), checks the media session with `dumpsys`, and presses the media
keys. Start it with the phone unlocked. On the Nord: reading went on the
whole time; gaps between chunks 13 ms or less, but for two of about 0.75 s
with the screen off (not heard by ear).

## Go to (ST-16)

**Go to**, beside the speed in the player, opens a sheet to jump to a
section or a page while listening. After a jump, the player offers a way
back for a short time.

- **The sheet** (`go_to/go_to_sheet.dart`): ST-11's Section and Page tabs,
  without the stop option. The section being read is marked "Now", and
  the list opens with it in view. The Page tab uses ST-11's page field
  and checks; "Go to page 7" or the keyboard's Done jumps. With no
  sections, only the Page tab shows.
- **A jump** (`go_to/go_to.dart`): playing, reading starts at the target;
  paused or not started, the place moves there and stays paused. A page
  with no text goes to the next page with text, with the "skipped" note.
  A target outside the kept scope (say "Section only") reads from the
  target to the end of the document. Going to the sentence being read
  does nothing.
- **Return** (`go_to/jumped_banner.dart`): "Jumped from page 57" and
  "Return to where you were", under the header. It stays for 30 seconds
  of listening at the new place; paused time doesn't count. A second jump
  keeps the first place and starts the 30 seconds again. Return brings
  back the place and its scope. Stop, the end or a new document close it.
  Back and Forward 15 and the section buttons don't offer Return.
- **The resume position** (`resumePositionProvider`): where you were while
  Return is offered, otherwise the reading position. After a Stop during
  that time, it stays where you were. ST-17 saves it.

## Save and resume (ST-17)

The document and the place in it are kept when the app closes, even when
the phone kills it. After a restart, Play goes on from the saved sentence.

- **Keeping the document** (`resume/kept_document.dart`): when a document
  becomes Ready, `ready.json` (what Ready showed) goes in its import
  folder, and `kept.json` in the imports folder names it. At start,
  `main` reads the library (ST-18, `load()`) and opens the document
  `kept.json` names. The preview, the "Start from" choice and the voice
  come back as before. A missing or bad file means no open document.
  Since ST-18, other documents stay in the Library.
- **Saving the place** (`resume/place_saver.dart`): `place.json` holds
  ST-16's resume position, at the start of the sentence, with the scope
  being read, and whether reading had finished. It is written on Pause,
  Stop, the end, a failure, the Return time ending, Return, and the app
  being hidden or closed. While playing, it is written when the sentence
  changes, at most once every 2 seconds. Each file is written to a
  temporary file, then renamed, so a kill never leaves half a file. A
  failed write is tried again at the next save.
- **Resuming** (`reading_controller.dart`): after a restart, reading is
  idle with the saved place, so the bar, the player and Home show it
  before Play. Play resolves the saved scope (the whole document if it no
  longer fits), finds the place with the ST-01 rules, and starts at the
  sentence. If the place had to move, the note says "Your place moved to
  page N." After the end, Play starts the scope again. Stop keeps the
  place too. A new "Start from" choice clears it.
- **Continue listening** (`home/continue_card.dart`): on Home, above
  "Turn a document into audio", while a document is kept. It shows the
  title, the place ("3. Pricing · Page 42 of 120", or "Finished"), a
  progress bar (page out of pages), and the voice and speed. Play resumes
  and opens the player; while reading it is Pause. Tapping the card opens
  the preview. To a screen reader the card is one item and Play is
  another ("Resume playback").

## Library (ST-18)

Every document read to the end is kept, until the user deletes it. One
of them is open: the one the preview, reading, the player, Home's
"Continue listening" card and the lock screen use.

- **Keeping** (`library/library_store.dart`): each document is a folder
  in `<app support>/imports/`. Besides ST-09 to ST-17's files it has
  `item.json`: the title (if renamed), the map's title, favourite, date
  added, last played, pages and page kind. At start, `load()` lists every
  folder with a map and `ready.json`, gives ST-17's kept document an
  `item.json`, and removes unfinished or broken folders. Files are
  written whole (a temporary file, then renamed).
- **The open document** (`resume/kept_document.dart`,
  `openDocumentProvider`): Ready opens the new document; tapping an item
  opens it. Opening another stops reading and saves its place first.
  `kept.json` names the open one, so a restart opens it again. The
  preview's Back keeps it.
- **The list** (`library/library.dart`, `libraryProvider`): add, open,
  rename, favourite, delete. Each change is saved before the list
  changes; if the write fails, the list stays as it was.
- **Finding** (`library/library_view.dart`): filters All, Processing (the
  import being read), Completed and Favorites; sort by recently played
  (never played last) or recently added, kept with `shared_preferences`;
  search by title, ignoring case and accents.
- **The screen** (`library/library_screen.dart`): header and sort menu,
  search, filter chips, a lazy list (200 items start in about 0.5 s on
  the Nord), the empty library, "No documents match", and the storage
  line. Each card (`library_item_card.dart`, lines in
  `library_lines.dart`) shows the type, title, an "Open" label, the
  place and voice, a progress bar, the status and the date added. A card
  reads its own map's sections and voice once, when first shown.
- **The item menu** (`library/library_menu.dart`, from More or a long
  press): Resume from… (`resume_from_sheet.dart`: ST-16's Go to sheet
  with a "Last position" row; a section or page uses `goTo.startAt`, so
  Return is offered), Rename (1 to 120 characters; the new title shows
  on Home, in the preview, the player and on the lock screen, through
  `documentTitleProvider`), Add to or Remove from favourites, and Delete
  (asks first; deleting the open one stops reading and closes it).
- An item whose files can't be read offers Delete.

## Sleep timer (ST-19)

- **Sleep** in the player opens a sheet: 15, 30, 45 or 60 minutes, End of
  section, or Custom (1 to 180). The button shows the time left.
- **The timer** (`sleep/sleep_timer.dart`) counts only while reading.
  `ShravyaApp` keeps it, so it runs with the player closed.
- **The fade:** in the last 30 seconds reading gives the engine one
  sentence at a time, each quieter (a new volume counts only for the next
  text). It stops at a sentence end, or 15 seconds after the time. The
  place kept is where the fade began.
- **End of section:** reading keeps the next section's first chunk back
  and pauses there, with no fade.

## Privacy (ST-25)

- **Settings** has a Privacy section: "Your documents stay on this phone.
  Shravya has no account and sends nothing." and a **Privacy policy** row.
- **The policy screen** (`privacy/policy_screen.dart`) shows
  `assets/privacy_policy.md`, an exact copy of `docs/privacy-policy.md`
  (a test fails if they differ: copy the docs file over after any change).
  A small parser (`privacy/policy_text.dart`) handles the few pieces the
  policy uses: headings, paragraphs, bullets, bold; the `<!-- -->` notes
  are left out. It works offline. The end shows the public link.
- **Backups:** imported documents (`files/imports/`) are left out of
  Android cloud backup and phone-to-phone transfer
  (`android/app/src/main/res/xml/`), and marked "do not back up" on iPhone
  at every start (`privacy/backup_exclusion.dart` and the
  `app.shravya/backup` channel in `AppDelegate.swift`). Settings are
  still backed up.
- **No internet:** CI fails if the release APK asks for a permission not
  in `tool/allowed_permissions.txt` (`tool/check_permissions.sh`). Adding
  one means updating the policy and `docs/store-privacy.md` too.

## Where things are

| Path | What |
|---|---|
| `lib/src/theme/tokens.dart` | Every colour, font, size and corner. Change the look here only. |
| `lib/src/theme/app_theme.dart` | Light and Dark `ThemeData` built from the tokens; text style helpers. |
| `lib/src/theme/theme_choice.dart` | The theme choice, saved with `shared_preferences`. |
| `lib/src/router.dart`, `lib/src/shell/` | Tabs (go_router), bottom bar, back button. |
| `lib/src/preview/` | The preview (ST-10): document and chunk cache, start point, screen. |
| `lib/src/start_from/` | The "Start from" card (ST-11): state, view, full section list, `scope.json`. |
| `lib/src/voices/` | Voices (ST-12): engine, names, choice, saved voices, sample, Voices tab, document voice; "Get more voices" (ST-26). |
| `lib/src/reading/` | Reading (ST-13): chunks, feed, controller, speed, listening bar. |
| `lib/src/player/` | The player (ST-14): screen, jumps, Text and Wave views, the view choice. |
| `lib/src/background/` | Background and lock screen (ST-15): media controls, bridge, interruptions, the silent sound. |
| `lib/src/go_to/` | Go to (ST-16): jumps, Return, the resume position, the sheet, the banner. |
| `lib/src/resume/` | Save and resume (ST-17): `kept.json`, `ready.json`, `place.json`, the place saver; the open document (ST-18). |
| `lib/src/library/` | The Library (ST-18): `item.json` and the start listing, the list, filter, sort and search, the screen, cards, the item menu, Resume from…. |
| `lib/src/sleep/` | The sleep timer (ST-19): the timer, the button and the sheet. |
| `lib/src/privacy/` | Privacy (ST-25): the policy parser and screen, the iPhone backup mark. |
| `lib/src/home/` | Home: the import card, and the "Continue listening" card (ST-17). |
| `lib/l10n/app_en.arb` | All text the user sees. Run `flutter gen-l10n` after changing it. |
| `assets/fonts/` | Manrope, Inter, Noto Sans Devanagari (variable fonts, OFL). |
| `assets/icons/` | Bottom bar and Home card icons, from the mockups. |
| `assets/icon/` | The app icon (a page in headphones): SVG sources and the 1024 px PNGs made from them. After a change, render the PNGs (for example with Chrome's `--headless --screenshot`) and run `dart run flutter_launcher_icons`. That tool also changes an iOS build setting in `project.pbxproj`; undo that part. |
| `lib/src/import/` | Import: picker, quick checks, store, reader, controller, screens; reading progress (ST-20). |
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
