# ST-14 · Audio player screen: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-05) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-05) |
| **Status** | Tasks approved, 2026-12-05. Done, 2026-12-05. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-14:`.

**Pushing:** ST-14 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Jumps (plan 3.2, 3.3)

- [x] **A1. The text walker:** `TextWalker` over `PreviewChunkSource`:
  spoken blocks forwards and backwards from a block, one page at a time,
  passing pages with no spoken text; `ScopeEdges` from a kept scope (spec
  3: "Section only" and page ranges use the scope; other scopes the
  document's first and last spoken block).
  - **Check:** unit tests: both directions across pages, a page with no
    text and a page of only headers and footers, the first and last page;
    edges for each ST-11 scope kind.
  - *2026-12-05:* done (`lib/src/player/text_walker.dart`). The walker
    gives each page's **stops** (the places reading can start) by running
    ST-13's chunker on that page, so stops are exactly ST-13's sentence
    starts and cut points. Each stop knows how many spoken characters come
    before it on its page; pages are kept (16 at most).
- [x] **A2. 15 seconds:** `skipTarget` (back and forward, 225 characters ×
  speed), with ST-13's sentence starts and cut points; at least one
  sentence; past the start edge → the start edge; past the end edge → "the
  end".
  - **Check:** unit tests at 0.5x, 1x and 2x; across blocks and pages; a
    page with no text; a long cut sentence; each edge; a scope of one
    sentence.
  - *2026-12-05:* done (`jumps.dart`). 0.5x is 113 characters (112.5,
    rounded; the spec said 112, now fixed).
- [x] **A3. Sections:** `sectionTarget` (next; previous with the 3-second
  rule, 45 characters × speed); the target is the section's first spoken
  block; turned off at the ends and the edges.
  - **Check:** unit tests: next and previous, less and more than 3 s read,
    first and last section, no sections, a section starting mid-page, each
    edge.
  - *2026-12-05:* done. `sectionTarget` takes the section list, not the
    whole map. A section with no spoken text of its own (its next section
    starts before any) is passed over by Next. With a scope that starts
    mid-section, Previous goes to the scope's start, not before. 23 tests.

## B. Reading changes and the kept switch (plan 3.4, 3.5, 3.9)

- [x] **B1. Move while paused, finish now:** `ReadingController.moveTo`
  (keeps or makes `paused`; Resume starts there) and `finishNow` (the end,
  as reaching it does).
  - **Check:** controller tests with the fake engine: moveTo from paused,
    idle and finished; Resume after moveTo starts at the target; finishNow
    shows the finished state; ST-13 tests still pass.
  - *2026-12-05:* done. `moveTo` resolves the kept scope when nothing
    was read yet, so Resume still stops at the scope's end. The controller
    now also gives its resolved scope (`resolved`), for the jump edges.
- [x] **B2. Player actions:** `PlayerActions`: Back and Forward 15, Previous
  and Next section; taps within 250 ms add up to one jump; playing →
  `startFrom`, paused → `moveTo`; the buttons' on and off state.
  - **Check:** tests: one tap, three quick taps (45 s, one restart), taps
    while paused, Forward past the end finishes, the on and off states.
  - *2026-12-05:* done (`player_actions.dart`). A tap of another button
    drops the waiting one. Several taps of Next or Previous section step
    one section each. The section buttons' state is a `FutureProvider`
    that follows the position.
- [x] **B3. The kept switch:** `PlayerView`, `PlayerViewStore`
  (`player_view`), memory store, opened in `main.dart`; first value Wave.
  - **Check:** unit tests: first value, kept after a restart, a bad value
    reads as Wave.
  - *2026-12-05:* done (`player_view.dart`), opened in `main.dart`.
    13 tests for B; reading and player tests: 98 pass.

## C. The screen (plan 3.1, 3.6 to 3.8, 3.10, 3.11)

- [x] **C1. Tokens, theme, strings, route:** the player tokens and
  `playerTheme()`; the strings; `Routes.player` on the root navigator; Play
  in the listening bar opens the player; the bar's "where" line opens it;
  Minimise and Back close it with reading going on; the player closes if
  the document goes away.
  - **Check:** widget tests for each way in and out; reading is not
    stopped by opening or closing; `no_literals_test` passes.
  - *2026-12-05:* done. `PlayerColors`, `PlayerSize` and
    `ShravyaColors.player` in the tokens; `playerTheme()`; 16 strings. Play
    and Play again open the player; Resume does not (the user who minimised
    it to read the text stays there). The bar's "where" line is now a button
    that opens the player, also when paused or finished. The ST-13 bar tests
    close the player after Play (`playFromBar`).
- [x] **C2. The screen:** header (Minimise, the switch, More options with
  the voice line and Stop), "Section 3 of 5", the heading, the page line,
  the progress bar with "Page 42" and the end page, the five controls, the
  speed button, the note; a scrolling layout.
  - **Check:** widget tests: each reading state; the lines move with the
    position; each button calls its action and is off when it should be;
    a document with no sections; Stop closes the player.
  - *2026-12-05:* done (`player_screen.dart`). With large text (over
    130%) or a screen under 600 high, the whole player scrolls and the
    middle panel has a fixed height; otherwise the middle takes the free
    space. The speed button keeps the bar's menu (`SpeedMenu`, now public).
- [x] **C3. Text view:** the blocks around the position, the sentence being
  read highlighted, kept in view (also inside a block taller than the
  panel), following paused by a user scroll until the next sentence.
  - **Check:** widget tests: the highlight covers exactly the sentence; it
    follows; it stays on pause; a tall block.
  - *2026-12-05:* done (`text_panel.dart`). The sentence's top comes from
    the paragraph's text boxes, so a sentence deep in a long block is
    scrolled to as well.
- [x] **C4. Wave view:** 21 bars in one `CustomPaint`, moving while
  playing, at rest otherwise, never moving with reduced motion, hidden from
  screen readers; the sentence under them.
  - **Check:** widget tests: moving while playing, still when paused,
    finished or failed; with `disableAnimations` no running animation; the
    bars are not in the semantics tree.
  - *2026-12-05:* done (`wave_panel.dart`). One controller, one painter.
    Widget tests can't use `pumpAndSettle` while the wave moves; they pump
    frames. Full suite: 495 pass.

## D. Accessibility and goldens

- [x] **D1. Accessibility and large text:** the ST-08 set on the player in
  each state, Text and Wave, the More menu, the speed menu; the app light
  and dark; 200% text on 360 x 640.
  - **Check:** tests pass; no overflow; turned-off buttons say so.
  - *2026-12-05:* done (`player_accessibility_test.dart`). Flutter's
    contrast check reads all the colours in a text's box, so it misreads
    two cases: text under an open menu, and the Text view's paragraph, which
    has two backgrounds (the highlight and the panel). There, the screen
    check is left out and each colour pair is checked from the tokens
    instead (all at least 4.5:1). Turned-off section buttons are "disabled"
    for screen readers. Full suite: 505 pass.
- [x] **D2. Goldens:** player Text and Wave, with the app light and dark
  (all four dark); preview goldens updated if the bar changed.
  - **Check:** made by CI in E1, checked by eye.
  - *2026-12-05:* cases `player_wave_*` and `player_text_*` (page 3 of
    2. Market, 1.25x, after the page 2 skip). A Windows trial looked like
    the mockup. The ST-13 `reading_*` case closes the player after Play.
    The images come from CI in E1.

## E. CI and phone

- [x] **E1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - 2026-12-05: pushed through `8822023`; golden run 47533538639 made the
    four player images (Wave and Text, the app light and dark: all dark)
    and updated `reading_*` (the bar's "where" line now has an arrow that
    opens the player). Checked by eye, committed in `1a8e16e`; check run
    47534514333 green. E2 then changed the Text panel's edge, so the
    `player_text_*` images are made again before the next push.
- [x] **E2. The player on the Nord:** an integration test opens the player
  while reading, times frames in profile mode with the wave moving and with
  the text following, and logs where Back 15 and Forward 15 land (in
  characters and in measured speech time).
  - **Check:** frames under 16 ms (95th percentile); Back and Forward 15 at
    1x move 10 to 20 seconds of speech.
  - 2026-12-05: passed on the Nord (`tool/nord_player_test.sh`). The
    voice reads 15.7 characters a second at 1x (the plan's guess: 15), so
    Forward 15 skipped 16.9 s of speech and Back 15 went back 17.7 s.
    Frames (95th percentile), wave moving: 4.0 ms build, 7.3 ms raster;
    text following: 13.4 ms build, 7.7 ms raster. Learned: the first run
    had 17.0 ms raster in the Text view; the panel's rounded clip was
    dropped (the text now scrolls inside the panel's padding) and the panel
    and the wave got their own repaint boundaries. The test now waits a
    second after the switch, so it times following, not switching.
- [x] **E3. (you) On the Nord by hand:** each control, a section only and a
  page range, both views and the switch kept after closing the app, reduced
  motion on, the app light and dark, largest text, TalkBack.
  - **Check:** as the spec says.
  - 2026-12-05: passed on the Nord, TalkBack too (checked by the user).
- [x] **E4. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - 2026-12-05: check run 47536729797 green (commit `ac27a1a`, with the new
    Text images); iOS run 47537385655 green (Linux and the iOS simulator
    build).

## F. Close

- [x] **F1. README** for `app/` (the player); `CLAUDE.md` status.
  - **Check:** read through.
  - 2026-12-05: "Player (ST-14)" in `app/README.md`, and `lib/src/player/`
    in its table; `CLAUDE.md` has ST-14 Done, the player folder and
    `tool/nord_player_test.sh`.
- [x] **F2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - 2026-12-05: all 6 met ([verification.md](verification.md)); the story
    table shows ST-14 Done.
