# ST-13 · Native TTS engine with chunking and position tracking: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-05) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-05) |
| **Status** | Tasks approved, 2026-12-05. Done, 2026-12-05. |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-13:`.

**Pushing:** ST-13 pushes are asked first. App pushes start the Linux `app`
run. Document-only pushes start nothing.

**(you)** marks steps that need you: a phone or a judgement call.

---

## A. Chunks (plan 3.1, 3.2)

- [x] **A1. The chunker:** `SpeechChunk`, `ChunkPart`, `chunkBlocks`:
  sentence ends from `sentenceEnds`, short sentences of one block joined up
  to 400 characters, long sentences cut at `, ; :` then at a space, a
  sentence over a page break (`continues`) as one chunk with two parts, a
  start offset and an end block.
  - **Check:** unit tests for each rule, `।` and abbreviations; every chunk
    ≤ 400 characters; the chunks of each block put back together equal its
    text, over every body block of the corpus documents used by the app
    tests.
  - *2026-12-05:* done (`lib/src/reading/speech_chunk.dart`). Headings are
    one sentence, and a lone number such as "3." is not a sentence end, so
    "3. Pricing is…" stays whole. When a split paragraph's two halves meet
    with no space between them, one space is added in the chunk text only.
    The corpus PDF, DOCX and TXT are covered exactly.
- [x] **A2. The chunk feed:** `ChunkFeed` over `PreviewChunkSource`: body
  blocks only, one page ahead, runs of pages with no spoken text attached
  to the next chunk, stop after the end block.
  - **Check:** unit tests: reads only the pages it needs (a counting
    source); an image-only page, a header-only page, a run of them, at the
    start and in the middle; each ST-11 scope kind stops in the right
    place; an empty scope gives nothing.
  - *2026-12-05:* done (`chunk_feed.dart`). It reads one page per step,
    plus the next page when a paragraph runs over the break. Pages that
    ST-01's resolver skipped before the start are told with the first chunk.
    No explicit read-ahead: the controller's 3 queued chunks give the time.

## B. Engine and speed (plan 3.3, 3.4)

- [x] **B1. The engine, extended:** `SpeechEngine` (`prepare`, `enqueue`,
  `speech` events) on `FlutterTtsEngine`; queue mode per use; the speech
  owner; the fake engine replays Started, Word, Done and Failed, also late.
  - **Check:** unit tests of the event mapping from `flutter_tts` handler
    calls; ST-12 tests still pass; a sample still flushes the queue.
  - *2026-12-05:* done. The `VoiceEngine` interface gained `prepare`,
    `enqueue` and a `speech` event stream, rather than a second interface:
    one `flutter_tts` object has one set of handlers. Android sets the
    queue mode (1 for reading, 0 for a sample); iOS always queues and
    `stop` clears it. A sample can now pass a rate. The speech owner moves
    to C2, with the rest of "one speaker".
- [x] **B2. Speed:** the 7 steps; the Android and iOS rate tables; the kept
  speed in `shared_preferences`.
  - **Check:** unit tests: each step's rate on both platforms; kept after a
    restart (fake preferences); first use is 1.0x.
  - *2026-12-05:* done (`speed.dart`). Key `reading_speed`; an odd kept
    value reads as the nearest step. The store is opened in `main.dart`.
- [x] **B3. (you) Early phone probe:** a small integration test queues 20
  real chunks on the Nord and logs the gap between each Done and the next
  Started, and the word events.
  - **Check:** gaps ≤ 150 ms and word events arrive. If not, decide the
    change (join more sentences) before C.
  - *2026-12-05:* run on the Nord (`tool/nord_reading_probe.sh`, profile
    mode, voice `en-in-x-ena-local`, 1.0x). 20 chunks, queued 3 ahead:
    gaps between a Done and the next Started 1 to 12 ms (median 3 ms).
    Word events for every chunk (27 each), always with the chunk's own
    text. The first word came 2.6 s after the first request: this voice
    had not been loaded yet (as in ST-12 F2). No change needed.

## C. Reading controller (plan 3.4)

- [x] **C1. Play, position, end:** `readingProvider`: play a resolved
  scope, keep 3 chunks queued, the position from Started and Word, the
  finished state, the generation number.
  - **Check:** controller tests with the fake engine: the position after
    each event (block, offset, page, section); never more than 3 chunks
    queued; each ST-11 scope kind and a tapped block finish in the right
    place; late events after a stop are ignored.
  - *2026-12-05:* done (`reading_controller.dart`). Late events need no
    separate check beyond the run number: a Done before the new head's
    Started is dropped, and events are ignored unless reading is active.
- [x] **C2. Pause, resume, start from, speed, errors:** pause at the
  sentence start; resume; start from a mid-sentence position; a speed
  change restarts at the sentence, a burst restarts once; failures and
  network failures; the skipped-pages note; pause on going to the
  background; one speaker (a sample stops reading, reading stops a sample).
  - **Check:** controller tests for each; pause then resume repeats at most
    one sentence.
  - *2026-12-05:* done. No speech-owner provider: a sample pauses reading
    (it keeps its place) and reading stops a sample, which was enough.
    Full suite: 430 pass.

## D. Screens (plan 3.5)

- [x] **D1. Strings and the listening bar:** the strings; the bar in every
  state (idle with "Play" or the scope label, playing, paused, finished,
  failed); the speed menu; "Page X of N" with about and virtual pages and
  the section; the note as a live region; ST-10's "Listening comes in a
  later version" line removed.
  - **Check:** widget tests for each state and button; the speed menu
    changes the speed; the scope label matches ST-11's.
  - *2026-12-05:* done (`listening_bar.dart`, 25 strings). The bar is
    pinned under the preview's text, not in its header as the plan said:
    in the header it scrolled away as the text followed the reading, and
    Pause went with it. "Play" names the scope only for "section only"
    and a page range; the line above already says where other scopes
    start. A picture of the screen showed the bar was not full width at
    first; fixed. The contrast check read text that touched the bar's
    border as unreadable: the preview accessibility tests now scroll a
    little so no line touches the edge (`withUncutPreviewText`).
- [x] **D2. The voice row, following, leaving:** the speed in the voice row;
  the text follows the block being read; "Back to where it's reading" after
  the user scrolls; leaving the preview (Back, a tab) stops playback.
  - **Check:** widget tests for each; ST-10 to ST-12 tests still pass.
  - *2026-12-05:* done. The text follows until the user scrolls; then
    "Back to where it's reading" shows until it is tapped (no 5-second
    timer, as the plan had: simpler to predict). Leaving the preview
    stops reading (Back, another tab). Full suite: 439 pass.

## E. Accessibility and goldens

- [x] **E1. Accessibility and large text:** the bar in every state and the
  voice row with the speed.
  - **Check:** accessibility tests (ST-08 set), both themes; 200% text on
    360 x 640 with no overflow; screen reader labels for each button
    ("Pause reading", "Speed, 1.25x").
  - *2026-12-05:* done (`reading_accessibility_test.dart`). Found a real
    TalkBack fault: the relabelled Pause, Resume and Stop buttons had lost
    their tap action for screen readers; fixed. At 200% text the bar
    stays within 40% of the screen and scrolls inside.
- [x] **E2. Goldens:** preview goldens updated for the bar and the speed;
  new cases for the bar while playing, in both themes.
  - **Check:** made by CI in F1, checked by eye.
  - *2026-12-05:* cases `reading_light` and `reading_dark` (reading page
    3 at 1.25x, after page 2 was skipped). A Windows trial looked right.
    The images come from CI in F1, with the updated preview images.

## F. CI and phone

- [x] **F1. (you) Push, asked first;** goldens made by a hand-started run,
  checked and committed.
  - **Check:** the `app` run is green.
  - 2026-12-05: pushed through `f7a0b16`; the `app` run was green. Golden run
    47525415274 made `reading_light` and `reading_dark` (the bar pinned at the
    bottom, full width, with the skipped-page note) and updated the preview,
    preview sheet and Start from images (the Play bar replaces the "later
    version" line; the voice row ends in "· 1x"). Checked by eye.
- [x] **F2. Reading on the Nord:** an integration test reads a 10-page
  document with the real engine (gap log, time to first word) and starts a
  1,000-page one; a profile-mode scroll of the preview while reading.
  - **Check:** gaps ≤ 150 ms; first word < 1 s (voice loaded); the
    1,000-page start within 20% of the 10-page start; no dropped frames.
  - 2026-12-05: passed on the Nord (`tool/nord_reading_test.sh`). Start
    after Play 250 ms (10 pages) and 248 ms (1,000 pages); first Play ever
    2.0 s (voice loading, not measured). 28 gaps, longest 13 ms, median 3.
    Scrolling while reading: 1,137 frames, 95th percentile 7.7 ms build and
    9.6 ms raster; reading went on. Learned: the first try compared a second
    Play on an open document (154 ms) with a freshly opened one (294 ms) and
    failed the 20% check; both starts now come from a freshly opened
    document.
- [x] **F3. (you) On the Nord by hand:** play, pause, resume, stop, every
  speed, a section only and a page range, a page with no text, a Hindi
  document, a sample while reading, going to the background, dark theme,
  largest text, TalkBack.
  - **Check:** as the spec says, and no audible gaps.
  - 2026-12-05: passed on the Nord, TalkBack too (checked by the user).
- [x] **F4. (you) iOS build:** `app.yml` started by hand with `ios: true`,
  asked first.
  - **Check:** green.
  - 2026-12-05: run 47527590165 (commit `2ada455`): Linux and the iOS
    simulator build green. The push run for the same commit was cancelled
    by the workflow's concurrency rule when the hand run started; the hand
    run's Linux job ran the same checks.

## G. Close

- [x] **G1. README** for `app/` (reading); `CLAUDE.md` status.
  - **Check:** read through.
  - 2026-12-05: a "Reading (ST-13)" part in `app/README.md`; `CLAUDE.md`
    status, the reading folder and the phone test.
- [x] **G2. Verification** against spec section 8 in `verification.md`;
  story table updated.
  - **Check:** every criterion met.
  - 2026-12-05: [verification.md](verification.md): all 6 criteria PASS.
