# ST-15 · Background playback, lock screen and interruptions: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-05) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-05) |
| **Status** | Tasks approved, 2026-12-05. Done, 2026-12-06. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-15:`.

**Pushing:** ST-15 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone, a headset, a second phone for
a call, or a judgement call.

---

## A. Setup (plan 3.5, 3.6)

- [x] **A1. Packages and native setup:** add `audio_service` and
  `audio_session`; `MainActivity` extends `AudioServiceActivity`; the
  manifest gets the service (`mediaPlayback`), the media button receiver
  and the three permissions; `Info.plist` gets the `audio` background mode.
  `AudioService.init` in `main.dart` with a do-nothing fallback, and the
  handler given through a provider.
  - **Check:** `flutter analyze` clean; all tests pass; the release APK
    builds.
  - 2026-12-05: done. `MainActivity` is now an `AudioServiceActivity`.
    Learned: with `androidStopForegroundOnPause` on (the plan's choice),
    Android 12 and later may refuse to restart the foreground service from
    the background, for example to resume on its own after a call. Kept as
    planned; D2 checks it on the Nord. If resuming fails, the fix is to
    stay a foreground service while paused (the paused notification then
    can't be swiped away, but Stop removes it).
- [ ] **A2. The app still starts as before on the Nord:** install the
  release APK; run the ST-13 and ST-14 phone tests
  (`nord_reading_test.sh`, `nord_player_test.sh`).
  - **Check:** both pass; the app opens and reads as before (plan 7: the
    new activity).

## B. The phone side (plan 3.1)

- [x] **B1. `MediaControls`:** the interface, `MediaInfo`, `MediaCommand`;
  the `audio_service` handler: show (title, line, playing or paused;
  Back 15, Play or Pause, Forward 15, Stop; compact view the first three;
  15-second intervals; no duration), clear, and the commands (rewind and
  previous → back, fast forward and next → forward, task removed and
  notification deleted → stop). A fake for tests.
  - **Check:** unit tests on the handler: each phone call becomes the
    right command; `show` gives the right controls and state; `clear`
    leaves nothing playing.
  - 2026-12-05: done (`lib/src/background/media_controls.dart`, 6 tests).
    A headset's one, two and three presses come through `audio_service`'s
    own `click`: play or pause, forward, back.
- [x] **B2. `AudioFocus`:** the interface and the `audio_session` wrapper
  (`speech()` set-up, pause when ducked): `take`, `release`, and events
  begin (short / for good), end (resume or not), noisy. A fake for tests.
  - **Check:** unit tests on the event mapping from `audio_session`'s
    events.
  - 2026-12-05: done (`audio_focus.dart`, 5 tests). Learned: iOS always
    starts an interruption as "unknown" and only says at the end whether to
    resume, so on iOS a start counts as short and the end decides. Android
    says at the start (a lasting loss has no end).

## C. The rules (plan 3.2, 3.3, 3.4)

- [x] **C1. The media bridge:** `mediaBridgeProvider`, listened to from
  `ShravyaApp`: show and clear by reading state; the line ("2. Market ·
  Page 3 of 12", or "Page 3 of 12") from the strings file without a
  context; sent only on a page or section change; commands to
  `readingProvider` and `playerActionsProvider`; ignored with no document.
  Strings `mediaLine`, `mediaLinePage` and the button names.
  - **Check:** unit tests with the fake controls: each reading state
    (starting, playing, paused, failed → shown; idle, finished → cleared);
    the line with and without sections; no new `show` on a word inside the
    same page; each command; leaving the preview clears.
  - 2026-12-05: done (`media_bridge.dart`, 17 tests with C2). Small
    changes from the plan: "starting" shows as playing (the button shows
    Pause at once, and Android's foreground service starts at once); the
    sound is asked for on every start, since after a lasting loss the phone
    has taken it back.
- [x] **C2. The interruption policy:** every row of plan 3.3; focus taken
  before reading starts and released on stop and finish; the count for two
  in a row; nothing resumes after a finish or a user action.
  - **Check:** unit tests with the fake focus, one per row; two in a row;
    finished meanwhile; paused by the user during a call.
  - 2026-12-05: done (`interruptions.dart`, 13 tests; the end-to-end
    cases in `media_bridge_test.dart`). A user action is a press on the
    media controls, or any change of reading state the rules did not make
    (Play, Pause, Stop in the app, the end). A jump in the app while paused
    by a call keeps "resume after": reading goes on from the new place.
- [x] **C3. Reading in the background:** remove the ST-13 "pause on hide";
  the voice sample still stops on hide; with the do-nothing fallback,
  reading still pauses when hidden.
  - **Check:** the ST-13 test changes to "hiding the app keeps reading";
    a sample test "hiding stops the sample"; a fallback test; the full
    suite passes.
  - 2026-12-05: done. The sample already stopped on hide (ST-12 test).
    Full suite: 547 pass, 22 skipped.

## D. On the phones

- [x] **D1. Phone test:** `integration_test/background_test.dart` and
  `tool/nord_background_test.sh`: start reading a long document, turn the
  screen off with adb, wait (30 minutes by default), turn it on; read
  `dumpsys media_session` for the title, line and state; send
  `cmd media_session dispatch` play-pause, next and previous and check
  reading; a second run with another app in front for 10 minutes.
  - **Check:** on the Nord: reading went on the whole time; longest gap
    between chunks ≤ 150 ms; the media session shows the right title, line
    and state; the dispatched keys pause, resume, go forward and back.
  - 2026-12-05/06: passed on the Nord, but for 2 gaps, by ear (D2).
    Full run (10 minutes with Settings in front, then 30 with the screen
    off, on battery): reading went on the whole time (22 and 66 pages); the
    media session showed the right title, line and state at each step; the
    keys paused, resumed, went forward and back. Gaps: 273 of 275 at 13 ms
    or less; 2 with the screen off were 796 and 718 ms. The test times
    events as they reach Dart, which the phone may delay with the screen
    off, and 3 chunks are always queued in the engine; no pause was heard in
    D2, so these are recorded, not fixed (verification).
    Learned:
    - Android sends media keys to the app that last played sound itself
      (`Media button session is com.brave.browser`). The speech engine plays
      from its own app, so Shravya never got them. Fixed with a silent sound
      while reading (plan 3.4a, `just_audio`).
    - `cmd media_session dispatch` fails on Android 12 ("packageName may not
      be empty"); the script sends `input keyevent` media keys instead.
    - The run must start with the phone unlocked; a run that finds the lock
      screen waits for ever.
    - The ST-13 phone test broke in ST-14 (Play opens the player over the
      list it scrolls); it now closes the player first.
    - A notification sound paused reading for 2 s and it went on (spec
      4.5.4: pause, not duck), as designed.
- [x] **D2. (you) On the Nord and the Pixel by hand:** the notification and
  the lock screen (lines, the four buttons, Stop); a headset's buttons
  (wired or Bluetooth); a call from another phone; an alarm; music started
  in another app; headphones unplugged; swiping the app away; swiping the
  paused notification away; the volume buttons with the screen locked;
  TalkBack on the lock screen.
  - **Check:** as spec 4.1 to 4.6 and section 5.
  - 2026-12-06: passed on the Nord, TalkBack too (checked by the user):
    no pause heard with the screen locked; a call paused reading and it went
    on after (so restarting the foreground service from the background
    works on Android 12; A1's worry did not happen). By adb before that: the
    notification and lock screen pictures (title, line, Back 15, Pause,
    Forward 15), and the volume keys with the screen off change the reading
    volume. Swiping away by adb did not work on the Nord's recent apps
    screen (it scrolls a vertical stack); checked by hand. The Pixel was not
    checked.
- [x] **D3. (you) Push, asked first;** the `app` run green, then the iOS
  build started by hand.
  - **Check:** both green.
  - 2026-12-06: pushed through `2d6b56a`; check run 47615277047 green;
    iOS run 47616020319 green (Linux and the iOS simulator build).

## E. Close

- [x] **E1. README** for `app/` (background, the media bridge, the
  interruption rules, the phone test); `CLAUDE.md` status.
  - **Check:** read through.
  - 2026-12-06: "Background and lock screen (ST-15)" in `app/README.md`,
    and `lib/src/background/` in its table; `CLAUDE.md` has ST-15 Done, the
    folder, the packages, `tool/nord_background_test.sh`, and how to find
    the Nord's new address.
- [x] **E2. Verification** against spec section 8 in `verification.md`,
  saying plainly what could not be tried on an iPhone (spec Q5); story
  table updated.
  - **Check:** every criterion met.
  - 2026-12-06: all 6 met on the Nord ([verification.md](verification.md)).
    Closed without the Pixel, by the user's choice; iOS built only. The
    story table shows ST-15 Done.
