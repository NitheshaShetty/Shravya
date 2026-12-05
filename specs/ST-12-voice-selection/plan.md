# ST-12 · Voice selection and preview: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-05 |
| **Status** | Plan approved, 2026-12-05 |
| **Next** | tasks.md (drafted) |

## 1. Approach in one paragraph

The phone's speech engine is reached through **`flutter_tts`**, the common
Flutter package for Android Text-to-Speech and iOS speech synthesis. The
app never talks to it directly: a small **`VoiceEngine`** interface (list
voices, the phone's default voice, speak a sample, stop) has one real
version over `flutter_tts` and a fake one for tests. Raw voices become
**`VoiceInfo`** objects with a readable name, the language in words, the
quality and "needs internet". Two pure functions do the thinking, both
unit-tested with made-up voice lists: **naming** (4.1) and the **automatic
choice** (4.5). The default voice is kept with `shared_preferences` (as the
theme is); a document's own voice is kept in **`voice.json`** in its import
folder (as ST-11 did with `scope.json`). The Voices tab and the preview's
voice row read the same Riverpod providers.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Phone voices, speaking | **`flutter_tts` 4.2.5** (new) | Android and iOS in one package, widely used. Its voice list gives what the spec needs: Android `name`, `locale`, `quality` ("very high" to "very low"), `network_required`, `features`; iOS `name`, `locale`, `quality` (default, enhanced, premium), `identifier`. Checked in its source. |
| Opening Android's speech settings (spec 4.6) | **`android_intent_plus` 6.1.0** (new) | Starts the `com.android.settings.TTS_SETTINGS` screen. iOS doesn't allow opening that screen, so it gets directions instead. |
| Default voice | `shared_preferences` (already used) | Same as the theme choice. |
| Everything else | Riverpod, go_router, the tokens, the string file | No other new packages. |

## 3. Key design

### 3.1 The engine interface

```
abstract class VoiceEngine {
  Future<List<RawVoice>> voices();      // installed voices only
  Future<RawVoice?> phoneDefault();     // the phone's own default voice
  Future<void> speak(RawVoice voice, String text);
  Future<void> stop();
  Stream<SampleEvent> get events;       // started, done, failed
}
```

- **Installed only:** Android lists voices that are not downloaded yet,
  with the feature `notInstalled`. Those are dropped.
- **Twins:** Google's engine often has a `-local` and a `-network` voice
  with the same sound. When both exist, only the local one is listed.
- **Voice id:** Android `name` (for example `en-in-x-ena-local`), iOS
  `identifier`. With the `locale`, that is what is saved.
- Android 11 and later need a `<queries>` entry for the
  `android.intent.action.TTS_SERVICE` intent in the app manifest, or the
  engine can't be found.
- One engine only: the phone's default (Google on the Nord and the Pixel).
  Choosing between engines is out of scope.

### 3.2 Names and languages (spec 4.1)

- **Readable name:** a name with letters, spaces and dots only ("Aditi",
  "Samantha") is shown as it is. Anything else (Android codes) becomes
  "[Language] voice N", numbered by the code's sorted order, so the same
  voice keeps its number.
- **Language in words:** a small built-in table of language and region
  names in English ("en" English, "hi" Hindi, "IN" India, ...), covering
  the languages Google's and Apple's engines have. A tag not in the table is
  shown as the tag. (Flutter has no locale display names; the string file
  stays English as in ST-08.)
- **Quality:** Android "very high" and "high", iOS "enhanced" and
  "premium" → "High quality"; the rest → "Standard"; unknown → nothing.

### 3.3 The automatic choice (spec 4.5)

One pure function:

```
chooseVoice(voices, documentLanguage, defaultVoice, phoneDefault, phoneLocale)
  -> Choice(voice, reason)   // reason: default, language, fallback, noLanguageVoice
```

It follows spec 4.5 step by step. Language match compares the first part
of the tag only (`en-IN` matches `en`). Unit tests cover each rule and each
tie-break with made-up lists.

### 3.4 Saved choices

```
shared_preferences:  defaultVoice = {"id": ..., "locale": ..., "name": ...}
imports/<documentId>/voice.json   = {"id": ..., "locale": ..., "name": ...}
```

- A saved voice is matched by `id` and `locale` against the current list.
  If it is not there, it is **missing** (spec 4.6): the saved entry stays,
  and the automatic choice gives the replacement, which the message names.
  The saved name is used in the message ("Aditi is no longer on this
  phone").
- A broken or unreadable file reads as "no choice", as ST-11's scope file
  does.

### 3.5 Providers

- `voiceEngineProvider`: the real engine; tests override it with the fake.
- `voicesProvider`: the voice list, read again when the app comes back to
  the front (`AppLifecycleListener`).
- `defaultVoiceProvider`: read and write the default.
- `documentVoiceProvider`: the open document's voice: its own, else the
  automatic choice, plus a missing-voice note.
- `sampleProvider`: which voice is speaking now. Only one at a time. It
  stops on leaving the screen and when the app goes to the background.

### 3.6 Screens

- **Voices tab** (replaces the ST-08 placeholder): title, the language
  filter (a row of chips that scrolls sideways; "All languages" first, then
  languages with counts, starting on the phone's language), and a lazy list
  of voice rows.
- **Voice row** (shared): name, language, quality and "Needs internet"
  tags, "Default" or "This document" mark, and a play or stop button with
  its own label ("Hear Aditi", "Stop"). Tapping the row chooses the voice.
- **Preview voice row:** above the "Start from" card, "Aditi · English
  (India)" and "Change". "Change" opens **`/home/preview/voice`**, the same
  list filtered to the document's language, where choosing sets the
  document voice and goes back.
- **Messages** (spec 4.6 and 5) sit above the list or under the row, as
  the ST-11 card's messages do (a live region for screen readers).

### 3.7 The sample (spec Q2)

- English: "Hello. This is how your documents will sound."
- Hindi: "नमस्ते। आपके दस्तावेज़ ऐसे सुनाई देंगे।"
- Other languages: the open document's first spoken sentence, if the
  document is in that language (from the first chunk, cut at 200
  characters); otherwise the English sentence.
- A sample that hasn't started after 5 seconds counts as failed ("Couldn't
  play the sample."); one that needs the internet and fails says so.

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Voices listed with name, language, quality | Unit tests: naming (readable names, Android codes, numbering stays the same), language names, quality labels, not-installed and twin voices dropped. Widget tests with the fake engine: the filter and counts, rows and tags, "All languages", 400 voices built lazily |
| 2 | A sample on tap | Widget tests: play, the stop button, a second row stops the first, leaving the screen and going to the background stop it, the error lines. On the Nord: a sample starts in under 1 s |
| 3 | Default voice from the document language | Unit tests of `chooseVoice` for each rule in spec 4.5 (`en`, `en-IN` region match, offline first, quality, `hi`, `unknown`, nothing installed). Widget test: the preview row names the voice |
| 4 | Last voice remembered; one per document | Tests: the default survives a restart (fake preferences); `voice.json` written and read back; a document voice doesn't change the default; a broken file reads as no choice |
| 5 | Missing voice: told, offered another | Widget tests: the message names the old and the new voice; "Choose another" opens the list; the saved choice is kept; no voices at all shows "Open speech settings" (Android) or the directions (iOS) |
| 6 | Section 6 on Android; iOS compiles | All above; accessibility tests (ST-08 set) on the tab, the row, "Change" and the messages, both themes, 200% text; goldens of the Voices tab in both themes and the preview golden updated. On the Nord: an integration test lists the real voices and times the list and a sample; then a hand check (samples, choosing, a document voice, removing a voice in the phone's settings, dark theme, largest text, TalkBack). iOS in CI |

## 5. CI

No workflow changes. App pushes start the Linux `app` run. One
hand-started `update-goldens` run and one run with `ios: true` at the end,
each asked first. `flutter_tts` has iOS code, so the iOS build is the check
that it compiles there.

## 6. Dependencies

Two new packages in `app/`: `flutter_tts` and `android_intent_plus`. No
change under `packages/`.

## 7. Risks

| Risk | What we do |
|---|---|
| Voice lists differ a lot between phones and engines | The naming and choice logic is pure and tested with lists copied from the Nord (saved as a test file from the integration test) and made-up iOS lists. |
| Google's engine reports voices as installed that still need a download | The sample fails cleanly with a message; the phone check removes and adds a voice to see what really happens. |
| The engine is slow to start the first time | The list shows "Loading voices…" until it is ready; the first sample may take longer, and the phone check measures it. |
| A test can't hear audio | Tests check what the engine was asked to say and with which voice (the fake records it); the phone check is by ear. |
| No Mac to try iOS voices | iOS builds in CI; the iOS voice fields are handled from the package's source, and real iOS voice lists are checked when an iPhone is available. |

## 8. Out of this plan

Reading the document aloud (ST-13), speed (ST-13, ST-14), custom and cloud
voices, choosing the speech engine, switching voice inside a document.
