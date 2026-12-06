# ST-17 · Save and resume listening position: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-06) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-06) |
| **Status** | Tasks approved, 2026-12-06. In progress. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-17:`.

**Pushing:** ST-17 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Keeping the document (plan 3.1)

- [x] **A1. The files:** `kept_document.dart`: `kept.json`, `ready.json`
  (ImportReady with ST-07's note), `place.json` (position, scope,
  finished); written to a temporary file, then renamed; bad or missing
  files read as nothing.
  - **Check:** unit tests: each file's round trip; a bad file; a missing
    file; a write leaves no temporary file behind.
  - *2026-12-06:* `lib/src/resume/kept_document.dart`; 13 tests in
    `test/resume/kept_document_test.dart`.
- [x] **A2. Ready keeps it, drop removes it:** `ImportController` writes
  `ready.json` and `kept.json` at Ready (both ways to Ready: readable, and
  "Listen to the N pages with text"); a new import and Done remove
  `kept.json` and the folder, as today.
  - **Check:** unit tests for each way in and out.
  - *2026-12-06:* 6 tests in `import_controller_test.dart`. A new import
    removes the kept document when it starts (as ST-09 drops the old one).
    `listenToTextPages` now returns its future, so the write can be
    awaited. The tests' folder list skips `kept.json`.
- [x] **A3. Start:** `main` reads the kept document before the first frame;
  `cleanUp(keep:)`; `ImportController.build` returns the kept Ready;
  `PreviewController.build` starts with the kept scope (resolved once the
  document opens); the voice comes from `voice.json` as now. Missing files:
  clean start, `kept.json` removed.
  - **Check:** unit tests: a start with a kept document (Ready, scope,
    voice); missing `manifest.json`; a bad `ready.json`; left-over imports
    still removed.
  - *2026-12-06:* `ImportStore.startUp`, `keptDocumentProvider`; 6 tests in
    `test/resume/start_test.dart` (left-over imports: A1's tests). A kept
    "Start from" choice that no longer fits gives the whole document.
    Full suite: 633 pass.

## B. Saving (plan 3.2)

- [x] **B1. The place saver:** what (ST-16's resume position at the
  sentence's start, and the scope being read); while playing, a write
  when the sentence changes, at most once per 2 s, the newest; at once on
  paused, idle, finished (`finished`), failed, ST-16's window closing or
  Return, the app hiding or detaching; one write at a time; a failure
  tried at the next trigger.
  - **Check:** unit tests with a fake clock and a memory store, each case
    in plan 4 row 1.
  - *2026-12-06:* `lib/src/resume/place_saver.dart`, kept on by
    `ShravyaApp`; 14 tests in `test/resume/place_saver_test.dart` (fake
    clock and timers, the app-hiding signal injected). Two changes to
    ST-16: its kept place (after a Stop in the window) now keeps its scope
    too, and Return closes the window after moving back, so the place
    saved at that moment is where you were. The "window closing by time"
    test uses ST-16's 300 ms real-time window. Full suite: 647 pass.

## C. Resuming (plan 3.3)

- [x] **C1. Idle with a place:** `ReadingController` starts idle with the
  kept place, scope and `finished`; Stop keeps the place; a new "Start
  from" choice clears it (and `place.json`); the ST-13 Stop tests changed
  to the new rule.
  - **Check:** unit tests; ST-13 to ST-16 tests pass.
  - *2026-12-06:* 9 tests in `test/resume/resume_test.dart`. No ST-13
    test needed changing: none relied on Stop forgetting the place. Also:
    Stop leaves a finished reading finished (leaving the preview calls
    Stop, and Home must still say "Finished"); a choice while paused
    leaves the paused place (as ST-11); `PreviewSettings.choices` counts
    the user's choices, so the kept scope coming back at start (A3) does
    not count as one.
- [x] **C2. Play from a place:** the saved scope resolved (whole document
  if it no longer fits); the place restored with ST-01's rules, with the
  note "Your place moved to page N." when it moved; starts at the
  sentence's start; finished starts the scope from its start. The bar's
  and player's lines show the place before Play.
  - **Check:** unit tests for each case in plan 4 row 2 (reading part).
  - *2026-12-06:* 6 tests. Finished starts the scope being read again,
    with or without a restart. The bar and the player already show any
    place reading has, so idle with a place shows there with no change.
    Full suite: 662 pass.

## D. Home (plan 3.4 to 3.6)

- [x] **D1. The "Continue listening" card:** heading, title, place line
  (sections or none; PDF, DOCX approx., TXT virtual; Finished; before any
  Play), Play and Pause (Play opens the player), progress bar, voice line;
  tapping opens the preview; strings.
  - **Check:** widget tests, each case in plan 4 row 3.
  - *2026-12-06: done, `lib/src/home/continue_card.dart`; 12 tests in
    `test/home/continue_card_test.dart`. Before any Play the card shows the
    start of the "Start from" choice (or page 1). Learned: the Play button
    needs `container: true`, or it merges with the heading into one
    screen-reader item. With `excludeSemantics`, the tap has to be given to
    `Semantics` too, or the screen reader cannot press it.*
- [x] **D2. Accessibility:** the ST-08 set on Home with the card, both app
  themes, 200% text on 360 x 640; the card as one screen-reader item and
  the Play button on its own; the card's colour pairs.
  - **Check:** all pass.
  - *2026-12-06: done, `test/home/continue_accessibility_test.dart` (5
    tests), all pass.*
- [x] **D3. Goldens:** Home with the card (light and dark).
  - **Check:** golden cases written; images made in E1.
  - *2026-12-06: `home_continue_light` and `home_continue_dark` written;
    looked at locally with a throwaway test (removed). Full suite: 678
    pass; one ST-16 real-time banner test failed under load and passes on
    its own (the known timing flake).*

## E. CI and phone

- [x] **E1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - *2026-12-06: the goldens run 47630444711 made `home_continue_light`
    and `home_continue_dark` (the other 30 unchanged); checked by eye and
    committed. The push run 47631537606 is green.*
- [x] **E2. The kill test on the Nord:** `integration_test/resume_test.dart`
  parts A and B and `tool/nord_resume_test.sh`; first find out whether
  `flutter drive` can start the app without reinstalling. Kill while
  playing (`am force-stop`, and `am kill` after Home), reopen, Play; 10
  times. If drive can't, the by-hand fallback (plan 4), with **(you)**.
  - **Check:** 10 of 10 resume in the sentence that was being read.
  - *2026-12-06: done with adb from the PC, not `flutter drive` (no
    reinstall, so the phone's real document, a 516-page PDF, was used).
    Each round: a screenshot saved on the phone and `am force-stop` in
    one command, reopen, the card, Play, a screenshot 0.8 s later; only
    the text panel was cropped from the pictures. **10 of 10 resumed in
    the sentence on screen at the kill.** `am kill` does nothing while
    playing in the background (the media service keeps the app alive);
    after Home and the headset's pause it kills the app: 3 of 3 resumed
    in the paused sentence. The user swiped the app away 10 times: 10 of
    10. Learned: a screenshot sent over Wi-Fi takes a second or two, and
    the first tries killed the app after it had read on; saving the
    picture on the phone fixed that. No `integration_test` or Nord
    script was written.*
- [x] **E3. (you) On the Nord by hand:** swipe the app away while
  playing, reopen: the card, then Play; Stop, close, reopen; finished;
  a new "Start from"; a new import removes the card's document; large
  text; TalkBack on the card.
  - **Check:** as the spec says.
  - *2026-12-06: passed on the Nord (release build), TalkBack too, by
    the user.*
- [x] **E4. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - *2026-12-06: run 47632300202 green (Linux and the iOS simulator
    build). Not tried on an iPhone.*

## F. Close

- [x] **F1. README** for `app/` (keeping the document, saving, resuming,
  the card); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-06: the "Save and resume (ST-17)" section, two rows in "Where
    things are", the intro and links up to ST-17; the Reading section's
    Stop line changed to the new rule. `CLAUDE.md`: ST-17 in progress;
    finished in F2.*
- [x] **F2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - *2026-12-06: `verification.md` written with what the tests show
    (criteria 1 and 3 pass in tests); criteria 2 to 4 wait for E1 to E4.
    Story table links added, still "In progress". Ticked when E1 to E4
    are done.*
  - *2026-12-06: E1 to E4 done; every criterion met. ST-17 is Done.*
