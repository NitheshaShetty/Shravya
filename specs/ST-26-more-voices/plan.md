# ST-26 · Get more voices: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-13 |
| **Status** | Plan drafted, 2026-12-13 |
| **Next** | The user's review, then tasks.md |

## 1. Approach in one paragraph

Both voice lists, the Voices tab and "Change", are drawn by the same
widget, `VoicePicker` (ST-12). So the "Don't see your language?" line is
added once, as the last part of that list. The button calls one shared
**voice download opener**, which replaces ST-12's "open speech settings".
On Android it asks the phone's default speech engine to show its download
screen, and falls back to the speech settings. Part 4.4 (a new voice shows
on return) already works: the voice list is read again on return, and a
document's voice is worked out again from it.

## 2. Packages

None new. `android_intent_plus` (already used) opens the screens, and
`flutter_tts` (already used) gives the default engine's name.

## 3. Key design

### 3.1 The opener (`lib/src/voices/get_voices.dart`, new)

- `getVoicesProvider`: a `Provider<Future<void> Function()>`, as ST-12's
  `openSpeechSettingsProvider` is now. That provider is removed, and its
  two uses move to the new one. Tests override it, as before.
- Android, in order:
  1. Ask the voice engine for the default engine's package
     (`VoiceEngine.defaultEngine()`, new; `flutter_tts` has
     `getDefaultEngine`). Usually `com.google.android.tts`.
  2. If an `android.speech.tts.engine.INSTALL_TTS_DATA` screen exists in
     that package (`canResolveActivity`), open it. This is the standard
     Android action that every speech engine can answer. It is the screen
     opened on the Nord on 2026-12-13.
  3. Otherwise open `com.android.settings.TTS_SETTINGS`, as now.
  4. Any error is caught. Nothing is shown (spec 7).
- iPhone: not called. There is no button there.
- The steps are a small function with the intents passed in, so a unit
  test can check the order without a phone.

### 3.2 Android manifest

`canResolveActivity` only sees screens the app declares it looks for
(Android 11 and later). The `<queries>` block gets one more `<intent>`, for
`android.speech.tts.engine.INSTALL_TTS_DATA`, next to the speech engine
entry from ST-12.

### 3.3 The line (`voice_list.dart`)

- `MoreVoices`, a new widget: the text "Don't see your language?" and an
  outlined button "Get more voices", full width, 48 dp high, as ST-12's
  buttons. On iPhone, the one line of directions instead (spec 4.2.4).
- `VoicePicker` adds it as the last sliver, after the rows, with the
  usual gap. It is part of the list, so it shows with every filter, and it
  scrolls with the voices. It is not shown while the list is loading, or
  with "No voices" (that has its own button).
- The button's semantics label: "Get more voices, opens your phone's speech
  settings".

### 3.4 The other two buttons

- `NoVoices`: the button text becomes "Get voices", and it calls the new
  opener.
- `DocumentVoiceRow` (the preview), for `noLanguageVoice`: the button text
  becomes "Get a Kannada voice" (`previewGetLanguageVoice(language)`), and
  it calls the new opener. The message above it stays.

### 3.5 Coming back (spec 4.4)

No new code. `VoicesNotifier` reads the list again on resume, and
`documentVoiceProvider` watches it, so the automatic choice runs again. A
voice the user chose for the document is the document's own voice, and is
kept. Tests prove both.

### 3.6 Strings (`lib/l10n/app_en.arb`)

New: `voicesMoreQuestion` ("Don't see your language?"), `voicesGetMore`
("Get more voices"), `voicesGetMoreHint` (the screen reader label),
`voicesMoreIos` ("Don't see your language? Add voices in Settings,
Accessibility, Spoken Content, Voices."), `voicesGetAny` ("Get voices"),
`previewGetLanguageVoice` ("Get a {language} voice"). `voicesOpenSettings`
is removed when nothing uses it.

## 4. Files touched

| File | Change |
|---|---|
| `lib/src/voices/get_voices.dart` | New: the opener (3.1) |
| `lib/src/voices/voice_engine.dart` | `defaultEngine()`; the fake engine gets it too |
| `lib/src/voices/voice_list.dart` | `MoreVoices`, added to `VoicePicker`; `NoVoices` button; old provider removed |
| `lib/src/voices/document_voice_view.dart` | "Get a Kannada voice" |
| `android/app/src/main/AndroidManifest.xml` | One `<queries>` intent |
| `lib/l10n/app_en.arb` and the generated files | Strings (3.6) |
| `test/voices/*` | New and updated tests (5) |
| `test/goldens` | New goldens; older Voices goldens may change |

## 5. Tests

| Test | What it checks |
|---|---|
| `get_voices_test.dart` (unit) | Download screen when it exists; settings when it doesn't; nothing, and no crash, when both fail; the engine's package is used |
| `voices_screen_test.dart` (widget) | The line and button at the end; with a filter and with "All languages"; the iPhone wording and no button; a tap calls the opener; not shown while loading |
| `document_voice_test.dart` (widget) | "Get a Kannada voice" calls the opener; after the fake engine gets a Kannada voice and the app resumes, the message goes and the voice row names it; a voice chosen for the document stays |
| "Change" screen test | The line shows below the list there too |
| Accessibility tests (ST-08 set) | The button's label; 48 dp; 200% text on 360 x 640, both themes |
| Goldens (Linux CI) | `voices_more` (the end of the list), `preview_get_voice` (light and dark) |
| On the Nord, by hand | The button opens Google's download screen; Kannada downloaded there shows on return; TalkBack reads the button |

## 6. Risks

| Risk | What we do |
|---|---|
| Another engine (Samsung) has no download screen | The fallback to the speech settings (3.1, step 3) |
| `getDefaultEngine` returns nothing on some phones | Skip step 2 and open the settings |
| Google's download screen changes its look | Nothing to do: Shravya only opens it |
| A download finishes after the user comes back | The voice shows on the next return (spec 5). Shravya does not watch the download |
| Older Voices goldens move if the line is in view | Update them on Linux CI, as before |
