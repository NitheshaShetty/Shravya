# ST-14 · Audio player screen: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-05 |
| **Status** | Plan drafted, 2026-12-05 |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

The player is a new screen on top of ST-13's `readingProvider`; it adds no
second way of speaking. Every jump (15 seconds, a section) works out a
**target position** and calls ST-13's `startFrom`, which already restarts
the queue at a sentence start; when paused, it only moves the kept
position. The target is found by a small **text walker** that reads spoken
text forwards or backwards, page by page, through the preview's
`PreviewChunkSource`, counting characters and sentence starts. That is pure
logic over blocks, so it is tested without a screen or an engine. The
screen itself is a full-screen route above the preview, dark through its
own theme built from new player tokens, with a Text view (the current
blocks, the sentence highlighted) and a Wave view (21 animated bars). The
listening bar opens it.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Reading, position, speed | ST-13's `readingProvider`, `speedProvider` | Already there. The player only calls them. |
| Sentence starts | ST-13's `sentenceStartsIn` | The same sentences the reading uses, so a jump lands where reading can start. |
| Section list and edges | ST-11's `map.sections`, `sectionAt`, `sectionEndPage` | Spec 3: the same list as the "Start from" card. |
| Wave animation | Flutter's `AnimationController` | 21 bars, one controller; no package needed. |
| Kept switch | `shared_preferences` (already used) | Key `player_view`, as the speed and theme are kept. |
| Everything else | Riverpod, go_router, the tokens, the string file | No new packages. |

## 3. Key design

### 3.1 The route (spec 4.1, Q2)

- `Routes.player = '/home/preview/player'`, a child of the preview route.
  It is pushed on the **root navigator** (`parentNavigatorKey`), so it
  covers the bottom tabs, and the preview stays mounted under it. Its
  `dispose` does not run, so ST-13's "leaving the preview stops reading"
  is not set off.
- A slide-up page (no slide with reduced motion). Minimise and Back pop it.
- **Play** in the listening bar calls `play()` and then pushes the player.
  The bar's "where" line becomes a button that pushes it ("Open player").
- If the preview's document goes away while the player is open, the player
  pops itself (spec 5).

### 3.2 The text walker (spec 4.7, 4.8)

```
class TextWalker {
  TextWalker(PreviewChunkSource source, Manifest map);
  /// Spoken blocks from [from] backwards / forwards, one page at a time.
  Stream<Block> back(String fromBlock);
  Stream<Block> forward(String fromBlock);
}

Future<Position> skipTarget(walker, map, Position at, {
  required int chars,          // 225 × speed for 15 s
  required bool back,
  required ScopeEdges edges,
});
```

- **Back:** start at the sentence start that holds `at`. Walk back through
  the spoken text, counting characters, until `chars` are counted. The
  target is the sentence start at or before that point. If that equals the
  starting sentence, take the sentence before (at least one sentence).
- **Forward:** from `at`, count `chars` forward; the target is the first
  sentence start at or after that point; at least the next sentence.
- Long sentences cut by ST-13 (over 400 characters) count their cut points
  as starts, so the target is a place reading can start (spec 5).
- **Edges:** `ScopeEdges { startBlock, endBlock }` from spec 3: for
  "Section only" and page ranges the resolved scope; otherwise the
  document's first and last spoken block. Past the start edge → the start
  edge. Past the end edge → `finished` (the controller's `_finish`, made
  callable as `finishNow()`).
- Pages with no spoken text give no blocks, so they are not counted and
  are passed (spec 4.7).
- At most a few pages are read for one jump (225 characters × 2 at 2.0x is
  under a page), through the preview's cache.

### 3.3 Section moves (spec 4.8)

- `sectionTarget(map, at, {required bool next, required int readChars,
  edges})` uses `map.sections` (the ST-11 list):
  - **Next:** the first section that starts after the current one;
    `null` (button off) when none, or when it starts past the end edge.
  - **Previous:** if `readChars` > 45 × speed (3 seconds), the current
    section's start; otherwise the section before; `null` before the
    first section or the start edge.
- `readChars`: how much of the current section has been read, counted by
  the walker from the section's start block to the position (usually on
  one or two pages; capped at the threshold, so it stops early).
- The target is the section's `startBlock` at offset 0; if that block is
  not spoken (a heading counts as spoken; a header does not), the first
  spoken block after it.

### 3.4 Quick taps (spec 4.7)

- A `PlayerActions` notifier gathers taps: each Back or Forward tap adds
  15 seconds to a pending total; 250 ms after the last tap (ST-13's
  `speedPauseProvider`), one target is worked out for the total and
  `startFrom` is called once. Section taps work the same, one step per
  tap.
- While a jump is pending, the screen already shows the pending direction
  is in progress by greying the "where" lines briefly (no new strings).

### 3.5 Paused and playing (spec 4.7)

- ST-13's `startFrom` starts reading. The player needs "move but stay
  paused": a new `ReadingController.moveTo(Position)` sets the kept
  position, keeps `paused` (or `idle` / `finished` → `paused`), and updates
  the screen; Resume then starts there. `startFrom` stays as it is for
  playing.

### 3.6 The screen (spec 4.2 to 4.6, 4.9 to 4.11)

`lib/src/player/player_screen.dart`, laid out as in the mockup, in a
`SingleChildScrollView` so 200% text scrolls:
- **Header:** Minimise (down arrow), the Text / Wave switch (a two-button
  group with `aria-pressed`-like selected state for screen readers), More
  options (a menu: "Read by {voice}" as a disabled line, "Stop reading").
- **Where:** "Section 3 of 5" (amber), the section name (Manrope 800, 30),
  "{title} · {page line}" (ST-13's `pageOf`). No sections: the title as the
  heading.
- **Middle:** Text or Wave (3.7, 3.8), taking the free space.
- **Progress:** a plain bar (not a slider: Q4) with "Page 42" and "Section
  ends p. 70" / "Ends p. 25". The section's end page comes from ST-11's
  `sectionEndPage`, worked out once per section and kept.
- **Controls:** Previous section, Back 15, Play/Pause (76 round, white),
  Forward 15, Next section, with the mockup's icons; turned-off buttons are
  dimmed and say so to screen readers.
- **Speed:** ST-13's speed menu, styled as the mockup's outlined button.
- **Note:** ST-13's `noteLine` as a live region under the progress bar.

### 3.7 Text view (spec 4.3)

- Reads the current page's blocks (and the next page's first one) from the
  `PreviewChunkSource`, keeps the spoken ones around the current block: one
  before, the current one, two after.
- Each block is a `Text.rich`; the current sentence (from the position's
  offset to the next sentence start, by `sentenceStartsIn`) is a span with
  the accent background and white text; the rest is the dim colour.
- **Keeping it in view:** a `GlobalKey` on the current block;
  `Scrollable.ensureVisible` when the block changes; inside a tall block, a
  `TextPainter` gives the sentence's top, and the panel scrolls to it.
  A user scroll pauses following until the next sentence starts.

### 3.8 Wave view (spec 4.4)

- 21 bars with the mockup's heights; colours: the middle five amber, the
  rest the accent's light tone. One `AnimationController` (1.1 s, repeat,
  reverse); each bar's scale is the curve at a phase offset
  (`(i × 0.13) mod 1.1`), between 0.35 and 1.0, as in the mockup CSS.
- `status == playing` → `repeat`; anything else → `stop()` and the bars
  ease to rest (scale 0.6). `MediaQuery.disableAnimationsOf(context)` →
  never repeat; the bars stand at rest.
- `ExcludeSemantics` around the bars; the sentence under them is plain
  text that screen readers read.

### 3.9 The switch, kept (spec 4.5)

- `PlayerView { wave, text }`, `PlayerViewStore` /
  `PrefsPlayerViewStore` (key `player_view`) / `MemoryPlayerViewStore`,
  opened in `main.dart`, as `speed.dart` does. First value `wave`.

### 3.10 Look (spec 4.11)

- New tokens in `tokens.dart`: `playerBackground #1B1A2E`, `playerPanel
  #242240`, `playerRaised #2E2C4A`, `playerLine #3A3858`, `playerText
  #FFFFFF`, `playerTextSoft #C9C7DD`, `playerTextDim #8F8DAA`, `playerAmber
  #E8A33D`, `playerWave #8B89F0`; the accent is the app's (`#3D3BB8`).
- `playerTheme()` in `app_theme.dart`: the dark `ThemeData` with the player
  colours, wrapped round the screen with `Theme`. A light status bar
  (`AnnotatedRegion<SystemUiOverlayStyle>`).
- The contrast of every text and colour pair is checked by the ST-08
  guideline tests (amber on the background is 7.9:1; dim text on the panel
  is 4.8:1, just over the 4.5:1 limit, so it is used only for the context text,
  not for anything to act on).

### 3.11 Strings

About 20 new strings in `app_en.arb`: the switch, Minimise, More options,
"Read by {voice}", "Stop reading", "Section {n} of {total}", "Section ends
p. {page}", "Ends p. {page}", "Page {page}", the five control labels ("Back
15 seconds", ...), "Open player", and the turned-off states.

### 3.12 Folders

`lib/src/player/`: `text_walker.dart`, `jumps.dart` (skip and section
targets, edges), `player_actions.dart` (quick taps), `player_view.dart`
(the kept switch), `player_screen.dart`, `text_panel.dart`,
`wave_panel.dart`. Changes in `lib/src/reading/` (`moveTo`, `finishNow`,
the bar's open button), `router.dart`, the tokens and the theme.

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | The controls and where you are | Unit tests: `skipTarget` back and forward at 0.5x, 1x and 2x, across blocks and pages, a page with no text, each scope kind's edges, at least one sentence, a long cut sentence; `sectionTarget` next, previous with less and more than 3 s read, first and last, no sections, scope edges. Controller tests: `moveTo` keeps paused; quick taps give one restart with the summed distance. Widget tests: the player opens from Play and from the bar; Minimise and Back keep reading; the labels ("Section 3 of 5", the page line, "Section ends p. 7") move with the position; each button calls the right action and is off when it should be; More menu, Stop; the speed menu |
| 2 | Text / Wave, remembered | Widget tests: Text highlights exactly the sentence being read and follows it; stays on pause; Wave is first; the choice is kept after a restart (fake store) and read back |
| 3 | Reduced motion | Widget test: with `disableAnimations`, no frames are scheduled by the wave while playing (`tester.hasRunningAnimations` is false); without it, the bars move while playing and stop on pause |
| 4 | Both themes, the player dark | Goldens: player Text and Wave, with the app light and dark (both images dark). Accessibility tests (ST-08 set: touch targets, labels, contrast) on the player in each state, Text and Wave, 200% text on 360 x 640 |
| 5 | 15 seconds lands as defined | The unit tests in row 1, and on the Nord by ear and stopwatch: Back 15 and Forward 15 at 1x move 10 to 20 seconds of speech |
| 6 | Section 6 on Android; iOS compiles | All above; ST-08 to ST-13 tests and goldens still pass. On the Nord: a profile-mode run with the wave and the text follow (frames under 16 ms), then a hand check (each control, a section only and a page range, both views, the switch kept, reduced motion, light and dark app, largest text, TalkBack). iOS in CI |

## 5. CI

No workflow changes. App pushes start the Linux `app` run. One
hand-started `update-goldens` run and one run with `ios: true` at the end,
each asked first.

## 6. Dependencies

No new packages. No change under `packages/`.

## 7. Risks

| Risk | What we do |
|---|---|
| 15 characters a second is far from the real voice (it varies by voice and language) | The Nord check (10 to 20 seconds for "15") tells us. If it is off, change the one number; measuring the real rate is the later option in spec Q1. |
| Keeping the highlighted sentence in view inside a long block is fiddly | `TextPainter` gives the sentence's position; tested with a block taller than the panel. If it is unreliable, the panel shows only the current block, scrolled to the sentence. |
| The wave's 21 animated bars cost frames on the Nord | One controller and one `CustomPaint`, not 21 widgets; checked in profile mode. |
| The player route on the root navigator and the shell's "leaving stops reading" rules clash | Widget tests for each way out (Minimise, Back, Stop, the preview going away). |
