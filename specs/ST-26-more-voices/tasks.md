# ST-26 · Get more voices: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) |
| **Plan** | [plan.md](plan.md) |
| **Status** | Approved, 2026-12-13. Done, 2026-12-13. |

Pushes are asked first. **(you)** marks steps that need you.

## A. The opener

- [x] **A1. The default engine:** `VoiceEngine.defaultEngine()`, and in the
  fake engine (plan 3.1, step 1).
  - **Check:** unit test: the engine's package name, or null.
  - 2026-12-13: done. `flutter_tts` has `getDefaultEngine` on Android only,
    so iOS gives null without asking. 3 new tests pass; analyze is clean.
- [x] **A2. The opener:** `get_voices.dart`, `getVoicesProvider`; the
  manifest `<queries>` line (plan 3.1, 3.2).
  - **Check:** unit tests: the download screen first, then the settings,
    then nothing and no crash.
  - 2026-12-13: done. 7 new tests pass; analyze is clean. The old
    "open speech settings" provider stays until B2 moves its two uses.

## B. The screens

- [x] **B1. The line at the end of the list:** `MoreVoices` in
  `VoicePicker`; the iPhone wording; strings (plan 3.3, 3.6).
  - **Check:** widget tests for spec 4.1, 4.2: each filter, "Change",
    iPhone, not while loading, a tap calls the opener.
  - 2026-12-13: done. 7 new widget tests; the full suite passes on the PC
    (905 tests, 42 goldens wait for Linux); analyze is clean.
- [x] **B2. The other two buttons:** "Get voices" and "Get a Kannada
  voice"; the old provider and string removed (plan 3.4).
  - **Check:** widget tests for spec 4.3.
  - 2026-12-13: done. "Open speech settings" and its provider are gone;
    the four tests that used them now check the new buttons. 905 tests
    pass on the PC; analyze is clean.
- [x] **B3. Coming back:** tests only (plan 3.5).
  - **Check:** a Kannada voice added to the fake engine shows after a
    resume; the "No Kannada voice" message goes; a voice chosen for the
    document stays.
  - 2026-12-13: done, no app code needed, as the plan said. 4 new tests:
    the waiting document picks up a new Tamil voice; nothing downloaded,
    nothing changes; a chosen voice is kept; the Voices tab shows Tamil.
- [x] **B4. Accessibility and golden cases.**
  - **Check:** the ST-08 set; 200% on 360 x 640, both themes. The full
    suite passes on the PC (goldens wait for Linux).
  - 2026-12-13: done. 6 new accessibility tests (the tab's end and
    "Change", both themes; 200% on 360 x 640); the button is 48 high.
    New goldens `voices_more_*` and `preview_get_voice_*`. 915 tests pass
    on the PC, 46 goldens wait for Linux. `voices_*` may change if the line
    is in view there.

## C. CI and phone

- [x] **C1. (you) Push, asked first;** goldens made on Linux, checked,
  committed.
  - **Check:** the `app` run is green.
  - 2026-12-13: pushed; goldens made (run 49076942616). New:
    `voices_more_*`, `preview_get_voice_*`. Changed: `voices_*` (the line
    shows under the four voices). All checked by eye.
    Green with them (run 49077841773).
- [x] **C2. (you) On the Nord by hand:** "Get more voices" opens Google's
  download screen; a language downloaded there shows in Shravya on return;
  "Get a Kannada voice" in the preview; TalkBack reads the button.
  - 2026-12-13: the user checked it: all working. Kannada downloaded from
    Google's screen showed in Shravya on return, and its sample speaks
    Kannada.
- [x] **C3. (you) iOS build,** asked first.
  - **Check:** the build passes; the iPhone line shows no button.
  - 2026-12-13: passed (run 49079347282). The iPhone wording is checked
    by a widget test.

## D. Close

- [x] **D1. README, `CLAUDE.md`, `verification.md`, story table.**
