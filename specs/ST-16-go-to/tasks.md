# ST-16 · Go to page or section during playback: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-06) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-06) |
| **Status** | Done, 2026-12-06 ([verification](verification.md)) |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-16:`.

**Pushing:** ST-16 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Jumps (plan 3.1, 3.2)

- [x] **A1. Starting on a page's first block:** check that ST-13's feed,
  started on a block that is not spoken (a header) or on a page with
  nothing to speak, starts at the first spoken text after it and gives the
  "skipped" note. Fix the feed if not.
  - **Check:** unit tests in `chunk_feed_test.dart`: a page starting with a
    header; a page with no text (note for that page); the last page with
    no text (the end).
  - *2026-12-06:* the feed found nothing when it started on a block that is
    not spoken. Fixed in `_readGroup`: it starts at the first spoken text
    after that block, on the same page or the next.
- [x] **A2. `ReadingController`:** `useScope(Scope, ResolvedScope)` and a
  public `sentencePosition`.
  - **Check:** unit tests: `useScope` changes the scope being read without
    speaking, and the next Play reads to its end; `sentencePosition` is the
    sentence start while playing, the kept place when paused.
  - *2026-12-06:* done; 2 tests.
- [x] **A3. Targets and the jump:** `GoToTarget` (section, page); the target
  position; the same sentence does nothing; the scope stays when its edges
  hold the target, else ST-11's "start from" scope; playing starts there,
  paused or not started moves there, finished moves there paused.
  - **Check:** unit tests for each case in plan 4 row 2, with each ST-11
    scope kind.
  - *2026-12-06:* 11 tests in `test/go_to/go_to_test.dart`. Scopes have no
    value equality, so tests compare `toJson()`. A "start from" scope
    resolves with no end block (to the end).

## B. Return and the resume position (plan 3.3)

- [x] **B1. The Go to controller:** `goToProvider`: "where you were" and its
  scope at the first jump; listening time (playing only); the window closes
  after `returnWindowProvider` (30 s); a second jump keeps the first place
  and restarts the time; `returnTo()`; closes on idle, finished and a new
  document; no window before anything was played.
  - **Check:** unit tests with a short window, each case in plan 4 row 3.
  - *2026-12-06:* 9 tests, window 300 ms.
- [x] **B2. The resume position:** `resumePositionProvider`.
  - **Check:** unit tests, each case in plan 4 row 4.
  - *2026-12-06:* 5 tests. Spec 4.5.5 needed one more field: after a Stop
    during a window, "where you were" is kept (`kept`, no banner) until
    reading starts again. Full suite: 580 pass.

## C. The screen (plan 3.4 to 3.6)

- [x] **C1. The Go to button and the sheet:** the button beside the speed;
  the sheet (title, tabs, `SectionRow` with "Now", `PageField` made public,
  range, hint, check, button, Done; no sections). Strings and tokens.
  - **Check:** widget tests, each case in plan 4 row 1; ST-11 tests still
    pass.
  - *2026-12-06:* `go_to_sheet.dart`, 11 widget tests. Found while testing:
    a page jump while paused left the place on the page's first block (a
    header), so the player named the section before, and a page with no
    text stayed on that page. Now a paused page jump moves to the first
    spoken text and gives the "skipped" note itself (`moveTo` takes
    `skipped`); 2 more unit tests. The "Now" row also says "now playing"
    to a screen reader. The player's goldens change (the new button):
    made again in E1. Full suite: 593 pass.
- [x] **C2. The banner:** under the header after a jump; Return; goes when
  the window closes; live region.
  - **Check:** widget tests (plan 4 row 3, screen part).
  - *2026-12-06:* `jumped_banner.dart`, under the header; one merged,
    live item for a screen reader. 5 widget tests in
    `go_to_sheet_test.dart`. The listening time is real time (a
    `Stopwatch`), so a 300 ms window failed once under the full suite's
    load: the widget tests use the 30 s window, and only the "goes after
    its time" test uses 300 ms. Full suite: 598 pass.

## D. Accessibility and look

- [x] **D1. Accessibility:** the ST-08 set on the player with the banner and
  on the sheet (both tabs), both app themes, 200% text on 360 x 640;
  the banner's colour pairs from the tokens.
  - **Check:** all pass.
  - *2026-12-06:* `go_to_accessibility_test.dart`, 10 tests. Flutter's
    contrast check misread the sheet's 14 px range and page message
    (3.67 and 4.36; the real colours are about 16:1 and 10:1). The sheet
    now uses 15 px for both (`PageField.helperStyle`), as ST-11 did for its
    messages. With the field focused the range still read 3.67, so the
    Page tab is checked with the field unfocused; the colour pairs are
    checked one by one. Full suite: 608 pass.
- [x] **D2. Goldens:** the player with the banner; the sheet, Section and
  Page tabs (the app light and dark).
  - **Check:** golden cases written; images made in E1.
  - *2026-12-06:* 6 cases in `golden_test.dart`: `player_banner_*`,
    `go_to_section_*`, `go_to_page_*` (light, dark). Goldens run on Linux
    only, so each setup was checked here by a throwaway test (the banner
    reads "Jumped from page 3"; the sheet has "Now"; page 7 typed). The 4
    `player_*` images change too (the Go to button); all made in E1.

## E. CI and phone

- [x] **E1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - *2026-12-06:* pushed. The golden run made 6 new and 4 changed player
    images (the Go to button), all checked by eye. It also showed Linux
    reading the sheet's page message as 4.36:1 (its colours are about
    10:1): that state now checks targets and labels, and the colour as a
    pair. The `app` run on `daafa7d` is green. Release APK on the Nord.
- [x] **E2. (you) On the Nord by hand:** Go to a section and a page,
  playing and paused; a page with no text; outside a "Section only" scope;
  Return, playing and paused; the banner going after 30 s of listening, and
  staying while paused; large text; TalkBack.
  - **Check:** as the spec says.
  - *2026-12-06:* passed on the Nord, TalkBack too (checked by the user).
- [x] **E3. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - *2026-12-06:* run 47624103075 green (iOS and Linux).

## F. Close

- [x] **F1. README** for `app/` (Go to); `CLAUDE.md` status.
  - **Check:** read through.
  - *2026-12-06:* a "Go to (ST-16)" section and the folder row in the
    README. CLAUDE.md says "in progress" until E2 and E3; F2 sets it to
    Done.
- [x] **F2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - *2026-12-06:* `verification.md`: all five pass. Story table and
    CLAUDE.md say Done.
