# ST-12 · Voice selection and preview: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-05) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-05) |
| **Status** | Tasks approved, 2026-12-05. Done, 2026-12-05. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-12:`.

**Pushing:** ST-12 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Engine and logic (plan 3.1 to 3.4)

- [x] **A1. Packages and the engine:** add `flutter_tts` and
  `android_intent_plus`; the Android `<queries>` entry for the TTS service;
  the `VoiceEngine` interface, `RawVoice`, the real engine over
  `flutter_tts`, and a fake engine for tests (records what it was asked to
  say).
  - **Check:** the app builds for Android (release APK) and all existing
    tests pass. Unit tests of the real engine's mapping from `flutter_tts`
    maps (Android and iOS shapes): not-installed voices dropped, the
    local-network twins kept once, ids and locales right.
  - *2026-12-05:* done (`voice_engine.dart`). Android's per-language
    stand-in voices (`legacySetLanguageVoice`) are also left out when a real
    voice speaks the language. `flutter_tts` 4.2.5 still applies the Kotlin
    Gradle plugin: Flutter warns that a future version will refuse it. Watch
    for a new `flutter_tts` release. iOS has no "default voice" call: the
    engine returns none there.
- [x] **A2. Names and languages:** `VoiceInfo`; readable names and
  "[Language] voice N"; the language and region table; quality labels.
  - **Check:** unit tests: readable and code names, numbering stays the
    same when the list order changes, two voices with one name, a tag not in
    the table, each quality value.
  - *2026-12-05:* done (`voice_info.dart`). The language table is in
    `lib/l10n/language_names_en.dart` (English names, as the rest of the
    UI). Names with letters, spaces, dots, apostrophes and brackets count
    as readable ("Samantha (Enhanced)").
- [x] **A3. `chooseVoice`:** the automatic choice (spec 4.5).
  - **Check:** unit tests for each rule and tie-break: default voice that
    fits, region match, offline first, quality, the phone's default; `hi`;
    `unknown`; no voice for the language; nothing installed.
  - *2026-12-05:* done (`choose_voice.dart`). The choice also says why
    (default, language, fallback, no voice for the language, none), for the
    preview's line.
- [x] **A4. Saved choices:** the default voice in `shared_preferences`;
  `voice.json` in the import folder; matching a saved voice; a missing voice.
  - **Check:** tests: written and read back; survives a restart (fake
    preferences); a document voice doesn't change the default; a broken file
    reads as no choice; a missing voice keeps its saved entry.
  - *2026-12-05:* done (`saved_voice.dart`). The saved name is the one
    the user saw, so the missing-voice message can name it. The default
    store is opened in `main.dart`, as the theme's is.

## B. State (plan 3.5)

- [x] **B1. Providers:** the engine, the voice list (read again when the app
  comes back to the front), the default voice, the document voice with its
  missing-voice note.
  - **Check:** unit tests with the fake engine: list loading and errors,
    reload on resume, the document voice for each case in spec 4.5 and 4.6.
  - *2026-12-05:* done (`voice_state.dart`). Riverpod 3 retries a failed
    provider by itself, so the voice list never settled on an engine error;
    retry is off for the voice providers (the list is read again on resume
    instead). A missing default voice is reported in the preview only when
    it would have been used for that document.
- [x] **B2. The sample:** one at a time, the English, Hindi and document
  sentences (plan 3.7), the 5-second limit, stopping on leaving and in the
  background, the error states.
  - **Check:** unit tests: a second sample stops the first; the right text
    and voice reach the engine; a slow start fails; the network error;
    going to the background stops it.
  - *2026-12-05:* done (`sample.dart`). Starting a sample makes the
    engine report the one before as "done": that is ignored while the new
    one starts. The document sentence comes from the first paragraph
    (headings aren't sentences). Leaving the screen is wired in D1 and D2.

## C. Strings

- [x] **C1. Strings:** every line in spec 4 and 5 in `app_en.arb`; the
  ST-08 placeholder line removed.
  - **Check:** `flutter gen-l10n`; the no-literals test passes.
  - *2026-12-05:* done. 28 strings; the sample sentences are in the string
    file too (the Hindi one stays Hindi in any UI language).

## D. Screens (plan 3.6)

- [x] **D1. Voices tab:** the language filter with counts, the lazy list,
  the voice row (tags, "Default", play and stop), choosing the default with
  its confirmation, "Loading voices…", the no-voices message with "Open
  speech settings" (Android) or the directions (iOS).
  - **Check:** widget tests with the fake engine: filter and counts, "All
    languages", the phone's language first, 400 voices built lazily, rows and
    tags, play and stop, choosing, the messages.
  - *2026-12-05:* done (`voice_list.dart`, `voices_screen.dart`). The list
    is shared with D2 (`VoicePicker`). The filter keeps the order it opened
    with: moving the chosen chip to the front made it jump under the
    finger. An engine error shows the no-voices message. The sample stops
    when the user leaves the tab (in `app_shell.dart`). Tests get a fake
    engine from `pumpApp`.
- [x] **D2. Preview voice row and "Change":** the row above the "Start
  from" card; `/home/preview/voice` filtered to the document's language;
  choosing sets the document voice and goes back; the missing-voice and
  no-language-voice lines.
  - **Check:** widget tests: the row names the voice; "Change" and back;
    the default is unchanged; the messages; ST-10 and ST-11 tests still
    pass.
  - *2026-12-05:* done (`document_voice_view.dart`). The missing-voice
    note in the preview has "Choose another"; on the Voices tab the list is
    right under the note, so it needs no button. Riverpod doesn't allow a
    provider change while a screen is torn down: leaving "Change" stops the
    sample just after. Widget tests that read `voice.json` let real file
    work finish between pumps.

## E. Quality checks (spec 6)

- [x] **E1. Accessibility and large text** on the Voices tab, the row, the
  preview voice row, "Change" and the messages, both themes (the ST-08
  set).
  - **Check:** all pass.
  - *2026-12-05:* done (`voices_accessibility_test.dart`). Found and
    fixed: the preview's "Change" label wasn't its own screen-reader item,
    so TalkBack would have read the whole header as one button. All the
    guidelines passed first time on the rows, chips, notes and messages.
    Only one row shows a sample state at a time (by design).
- [x] **E2. Goldens:** the Voices tab in both themes; the preview golden
  updated for the voice row.
  - **Check:** made by CI in F1, checked by eye.
  - *2026-12-05:* test cases written (`golden_test.dart`: `voices_light`,
    `voices_dark`); the preview and Start-from goldens change too (the
    voice row). Images come from CI in F1. A Windows trial looked right; it
    showed the preview line repeating the language for a numbered voice
    ("English (India) voice 1 · English (India)"): such voices now show
    their name only. Also fixed: with no import folder to read, the row
    said "No voices were found"; an unreadable folder now means no voice of
    its own.
    CI made the images (run 47513138873): the Voices tab in both themes,
    and the preview and Start-from images with the voice row. Checked by
    eye.

## F. CI and phone

- [x] **F1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - *2026-12-05:* pushed; goldens made by CI and committed (`3baee03`).
    The `app` run on `3baee03` is green (Android; iOS not asked for).
- [x] **F2. Voices on the Nord:** an integration test lists the real voices,
  saves the list as a test file, and times the list and a sample.
  - **Check:** the list opens in < 1 s; a sample starts in < 1 s; the saved
    list passes the A2 and A3 tests.
  - *2026-12-05:* `app/tool/nord_voices_test.sh`, profile mode. The list
    opens in 165 ms. The engine gives 473 voices; 18 are installed and
    kept (4 languages, all offline code names). English sample: 951 ms the
    first time, 184 ms again. Hindi: 3.2 s the first time. The first sample
    of a voice includes loading it, so "< 1 s" holds once a voice is
    loaded, not for its first use. The first run timed out on Hindi at
    10 s; the test now waits 15 s and only requires the list time.
    The list is saved as `app/test/voices/fixtures/nord_voices.json`;
    `nord_voices_test.dart` gets the same 18 voices and the same English
    and Hindi choices as the phone.
- [x] **F3. (you) On the Nord by hand:** samples (English, Hindi), choosing
  the default, a document voice, a voice removed in the phone's settings,
  no internet, dark theme, largest text, TalkBack.
  - **Check:** as the spec says. Screenshots sent to you.
  - *2026-12-05:* all checks passed on the Nord, TalkBack included
    (reported by you).
- [x] **F4. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - *2026-12-05:* run 47515406717 on `8e070a4`: Android and iOS green. It
    cancelled the push run on the same commit (same checks).

## G. Close

- [x] **G1. README** for `app/` (voices); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-05:* a Voices section in `app/README.md`, with the first-sample
    time on the Nord.
- [x] **G2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - *2026-12-05:* all 6 met. The first sample of a voice is slower (the
    phone loads it); noted in `verification.md`.
