# ST-13 · Native TTS engine with chunking and position tracking: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-05 |
| **Status** | Plan draft, 2026-12-05 |
| **Next** | Approval, then tasks.md |

## 1. Approach in one paragraph

Reading uses the same `flutter_tts` instance as the ST-12 samples, so one
engine object owns the phone's speech. A pure **chunker** turns blocks into
**speech chunks** (sentence-aligned, at most 400 characters), each knowing
which block offsets it covers. A **chunk feed** walks the document page by
page through ST-11's `PreviewChunkSource` (the same chunk cache as the
preview), so only a few pages are ever in memory and pages with no text are
noticed as they are passed. A **`ReadingController`** (Riverpod) keeps three
chunks queued in the engine ahead of the one being spoken, matches the
engine's start, word and done events to its own queue, and turns them into
an ST-01 position. Pause, speed changes and "start from here" all do the
same thing: stop the engine and start a fresh queue at a sentence start. A
plain **listening bar** in the preview drives it. Everything except the thin
`flutter_tts` layer is tested with a fake engine that replays events.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Speaking, queueing, word events, speed | **`flutter_tts` 4.2.5** (already used) | Checked in its source. Android: `setQueueMode(1)` queues requests (`QUEUE_ADD`); `speak.onStart`, `speak.onProgress` (Android 8+, with the request's `text`, `start`, `end`) and `speak.onComplete` come per request. iOS: `AVSpeechSynthesizer` queues each `speak` by itself and sends the same three events. `setSpeechRate` takes 0 to 1: Android doubles it (0.5 is normal), iOS uses it as is (0.5 is normal). |
| Sentence ends | **`sentenceEnds`** from `shravya_extract_core` (already a dependency) | The rule the extractors use: `.`, `!`, `?`, `।`, with the abbreviation list (spec 5). One rule everywhere. |
| Speed kept | `shared_preferences` (already used) | Same as the theme and default voice. |
| Everything else | Riverpod, the tokens, the string file | No new packages. |

## 3. Key design

### 3.1 Speech chunks (spec 4.1, Q2)

```
class SpeechChunk {
  final String text;              // what the engine is given
  final List<ChunkPart> parts;    // which block text it covers
  final List<int> sentenceStarts; // offsets in `text`
}
class ChunkPart { String block; int start, end; int page; String? section; int at; }
```

- `chunkBlocks(blocks, {startBlock, startOffset, endBlock})` is pure: it
  takes body blocks in reading order and returns chunks. It splits each
  block at `sentenceEnds`, joins short sentences of one block up to 400
  characters, and cuts a longer sentence at `, ; :` or else a space.
- **Paragraphs split at a page break** (ST-01 `continues: true`): the
  sentence that runs over the break is one chunk with two parts, so the
  voice doesn't stop mid-sentence at every page. This is the one case where
  a chunk spans two blocks (a refinement of spec 4.1, which didn't mention
  split paragraphs).
- The text sent is exactly the block text, so the chunks of a block put
  together give its text back (the spec 6 check). Whitespace between
  sentences stays at the end of the earlier chunk.

### 3.2 The chunk feed

- `ChunkFeed(doc, resolvedScope)` gives chunks one at a time
  (`Future<SpeechChunk?> next()`), reading pages through
  `PreviewChunkSource` (the preview's cache of 4 text chunks). It looks
  ahead one page, so a sentence over a page break can be joined.
- Only body blocks (`isSpoken`) are read. A page with none of them is a
  **page with no text**: the feed collects a run of them ("pages 7 to 9")
  and attaches it to the next chunk as `skipped`, so the message appears
  when reading gets there (spec 4.6). The map's `hasText` is not enough on
  its own: a page of only headers and footers has text but nothing spoken.
- It stops after `endBlock` (ST-11's resolved end), or at the last page.

### 3.3 The engine, extended

The ST-12 `VoiceEngine` gets the calls reading needs. `FlutterTtsEngine`
implements both, over one `FlutterTts`:

```
abstract class SpeechEngine implements VoiceEngine {
  Future<void> prepare(RawVoice voice, double speed); // voice, rate, queue mode
  Future<void> enqueue(String text);                  // queued after the others
  Stream<SpeechEvent> get speech; // Started, Word(text, start, end), Done, Failed{network}
}
```

- **Rate:** Android `setSpeechRate(0.5 × speed)` (the plugin doubles it,
  so 1.0x is Android's 1.0). iOS: a table from 0.5x to 2.0x around 0.5
  (iOS's normal), starting at 0.5x → 0.38, 2.0x → 0.62, tuned when an
  iPhone is available (risk 7).
- **Queue mode:** reading sets `QUEUE_ADD`; a sample sets `QUEUE_FLUSH`
  first, as now.
- **Matching events to chunks:** Android's start and done events carry no
  request id. The controller keeps its own queue (first in, first out);
  each `Started` is the head chunk, each `Done` pops it. Word events carry
  the request's text, which is checked against the head chunk; a mismatch
  (should not happen) re-syncs by text.
- **One speaker:** a `speechOwnerProvider` says who owns the engine (none,
  sample, reading). Starting either takes it and stops the other; each
  controller ignores events while it doesn't own the engine. A
  **generation number** is bumped on every stop, so late cancel or done
  events from an old queue are dropped.

### 3.4 The reading controller (spec 4.3 to 4.5)

`readingProvider` (Notifier) with state:

```
class ReadingState {
  ReadingStatus status;   // idle, starting, playing, paused, finished, failed
  Position? position;     // ST-01, updated at every word or sentence start
  double speed;
  SkippedPages? skipped;  // the last "Page 7 has no text" note
  bool networkFailure;
}
```

- **Play(scope):** take the engine, `prepare(voice, speed)`, make a feed
  from the resolved scope (ST-11's kept scope, or the whole document),
  queue 3 chunks; on each `Done`, queue one more. Three chunks of up to 400
  characters are 10 to 60 seconds of speech: plenty to hide reading the
  next page from disk.
- **Position:** on `Started`, the chunk's first part and the sentence
  start; on `Word`, the part that holds `start`, and the block offset
  `part.start + (start - part.at)`. The ST-01 `Position` is built with the
  document id and fingerprint from the map and the time it changed.
- **Pause:** stop the engine, keep the start of the current sentence (the
  last `sentenceStarts` entry at or before the last word) as the position.
  **Resume** and **start from a position:** a new feed from that block and
  offset (a mid-sentence offset is moved back to the sentence start).
- **Speed:** kept with `shared_preferences` (key `reading_speed`, default
  1.0). A change while playing is pause plus resume at the new rate, with a
  250 ms wait so a fast run of taps restarts only once (spec 5).
- **End:** the feed is empty and the last `Done` arrived: `finished`, with
  the scope for the message ("Finished pages 10 to 25.").
- **Errors:** `Failed` stops at the current sentence; `networkFailure` when
  the error is -6 or -7 (ST-12's `isNetworkError`) or the voice needs the
  internet.
- **Background (Q4):** an `AppLifecycleListener(onHide: pause)`.
- **Leaving the preview (Q3):** stopped in the same places the sample is
  (the shell on a tab change and on Back to Home, and the preview's
  dispose).
- **Gap log:** for the phone test, the controller keeps the time between
  each `Done` and the next `Started` (debug and profile builds only).

### 3.5 Screens (spec 4.7)

- **Listening bar** (`lib/src/reading/listening_bar.dart`), in the preview
  header where ST-10's "Listening comes in a later version" line is now
  (that line goes):
  - idle: one filled button, "Play", or the ST-11 scope label when a scope
    is kept ("Play pages 4 to 5", "Play 3. Pricing only");
  - playing or paused: Pause / Resume, Stop, the speed button ("1.25x",
    opens a menu of the 7 steps), "Page 12 of 120" (with "about" and
    "virtual" as in ST-10) and the section name;
  - finished: "Finished pages 10 to 25." and "Play again";
  - the skipped-page note and the error lines, as a live region.
- **Voice row:** the speed after the voice, "Aditi · English (India) ·
  1.25x", as in the mockup.
- **Following the text:** the preview already jumps to a block (ST-11's
  `jumps`). While playing it jumps when the block changes, unless the user
  has scrolled the list in the last 5 seconds; then a "Back to where it's
  reading" button shows instead.
- Strings in `app_en.arb` (about 15): the bar's buttons and labels, the
  finished and skipped messages, the errors.

### 3.6 Folders

`lib/src/reading/`: `speech_chunk.dart` (chunker), `chunk_feed.dart`,
`speed.dart` (steps, rates, the kept speed), `reading_controller.dart`,
`listening_bar.dart`. The engine changes stay in `lib/src/voices/`.

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Sentence chunks, no gaps | Unit tests of `chunkBlocks`: sentence ends, `।`, abbreviations, joining up to 400, long sentences cut at punctuation then spaces, a split paragraph, the scope's end block; the chunks of a block put back together equal its text, over a whole corpus document. Feed tests: pages read lazily, at most 3 chunks queued. On the Nord: the gap log over 10 pages, each ≤ 150 ms, and by ear |
| 2 | Position every sentence | Controller tests with a fake engine that replays Started, Word and Done: block, offset, page and section after each event; pause and resume repeat at most one sentence; stale events after a stop are ignored |
| 3 | Start anywhere, stop at the scope's end | Controller tests for each ST-11 scope kind (whole, start from page, section, section only, page range, a tapped block) and a mid-sentence position; the finished message |
| 4 | Speed 0.5x to 2.0x | Unit tests: the 7 steps and both rate tables; kept after a restart (fake preferences); a change while playing restarts at the sentence, a burst of changes restarts once. On the Nord: by ear |
| 5 | Pages with no text skipped and told | Feed and widget tests: an image-only page and a header-only page, at the start and in the middle, one page and a run of pages |
| 6 | Section 6 on Android; iOS compiles | All above; widget tests of the bar (states, the scope label, follow and "Back to where it's reading", leaving the preview and the background stop or pause it, a sample stops reading and reading stops a sample); accessibility tests (ST-08 set) on the bar in every state, both themes, 200% text; preview goldens updated. On the Nord: an integration test reads a 10-page document with the real engine (gap log, time to first word) and starts a 1,000-page one; a profile-mode scroll while reading (no dropped frames); then a hand check (play, pause, resume, stop, every speed, a scope, a page with no text, Hindi, dark theme, largest text, TalkBack). iOS in CI |

## 5. CI

No workflow changes. App pushes start the Linux `app` run. One
hand-started `update-goldens` run and one run with `ios: true` at the end,
each asked first.

## 6. Dependencies

No new packages. No change under `packages/` (the sentence rule is used as
it is).

## 7. Risks

| Risk | What we do |
|---|---|
| Android drops or reorders queued requests on some engines | The controller checks the word events' text against its queue and re-syncs; the Nord and the Pixel are both checked. |
| The gap between queued requests is longer than 150 ms on some engines | Measured on the Nord first (task early in the list). If it is, chunks join more sentences (fewer gaps) before anything else changes. |
| Word events are missing (Android 7 and older, some engines) | The position still moves at every chunk start, which is at most one sentence (spec 4.3 allows this). |
| A stop's late events confuse the new queue | The generation number drops them; tested with a fake engine that sends events late. |
| The Android plugin releases audio focus after every request | Harmless in the foreground; noted for ST-15, which handles audio focus. |
| `flutter_tts` warns about its old Kotlin Gradle Plugin | Known since ST-12; builds pass. Watched at each Flutter upgrade. |
| iOS speed sounds wrong without an iPhone to tune it | The iOS table is a starting point; the iOS build is checked in CI and the table tuned when a device is available. |
| A 1,000-page document is slow to start | The feed reads only the start page's text chunk; the phone test times it against a 10-page one. |

## 8. Out of this plan

The player screen, skip 15 seconds, previous and next section, sentence
highlight (ST-14); background, lock screen, headphones, audio focus (ST-15);
go to while playing (ST-16); saving the position (ST-17); a default speed in
Settings; generated audio.
