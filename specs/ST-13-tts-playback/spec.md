# ST-13 · Native TTS engine with chunking and position tracking: Spec

| | |
|---|---|
| **Story** | [ST-13](../../docs/story.md#st-13--native-tts-engine-with-chunking-and-position-tracking) |
| **PRD** | 8.5 (native TTS), 8.7 (playback speed), 8.7.1 (position model, edge cases) |
| **Design** | [design/README.md](../../design/README.md): `Preview` (the play button, the "1.25x" in the voice row). The full player (`Player`) is ST-14. |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md) (positions, scopes, `resolveScope`), [ST-10](../ST-10-text-preview/spec.md) (the text chunks, the preview), [ST-11](../ST-11-start-scope/spec.md) (the kept scope), [ST-12](../ST-12-voice-selection/spec.md) (the document voice) |
| **Used by** | ST-14 (the player screen and its controls), ST-15 (background, lock screen), ST-16 (go to page or section), ST-17 (saving the position) |
| **Status** | Spec draft, 2026-12-05 |
| **Next** | Approval, then plan.md |

## 1. Why

Up to now Shravya reads a document, shows it and lets the user choose where
to start. Nothing plays yet. This story makes it speak. A long document
(hundreds of pages) can't be handed to the phone's speech engine in one
piece: engines have a size limit, and a single huge request would freeze
the app and lose the place. So the text goes in small pieces, one sentence
or a few at a time, without gaps, while the app always knows exactly where
it is. That place is what the player (ST-14), going to a page (ST-16) and
resume (ST-17) are built on.

## 2. Scope

**In:**
- **Reading aloud** with the phone's speech engine (`flutter_tts`, as in
  ST-12) in the document voice (ST-12).
- **Chunks:** the spoken text is cut into sentence-aligned chunks and fed to
  the engine ahead of time, so there is no gap between them.
- **The current position** (block, character offset, page, section),
  updated at least once a sentence.
- **Start and stop by scope:** playback starts at the resolved start of the
  kept scope (ST-11) and stops at its end.
- **Play, pause, resume, stop**, and starting again from any ST-01 position
  (the base for ST-14's skip and ST-16's go to).
- **Speed** from 0.5x to 2.0x, kept on the phone.
- **Pages with no text** are skipped, and the user is told.
- A small **listening bar** in the preview to use all of this until the
  player exists (Q1).

**Out (later stories):**
- The player screen, back and forward 15 seconds, previous and next
  section, the sentence highlight (ST-14).
- Playing in the background, with the screen locked, the lock screen and
  headphone buttons, calls (ST-15). In ST-13 playback pauses when the app
  goes to the background (Q4).
- Go to page or section while playing, "Return to where you were" (ST-16).
- Saving the position across restarts (ST-17). In ST-13 it lives only while
  the preview is open.
- A default speed in Settings (later; the last speed used is kept).
- Generated audio files and cloud voices (PRD 8.6, phase 3).
- Changing voice inside a document when its language changes.

## 3. Terms

- **Spoken text:** the text of the body blocks (ST-01 `role: body`), the
  same text the preview shows unmuted. Headers, footers, page numbers and
  references are never spoken.
- **Sentence:** a piece of a block, ending at `.`, `!`, `?` or `।` (Hindi)
  followed by a space or the end of the block. A heading is one sentence.
- **Chunk:** one request to the speech engine: one sentence, or a few short
  ones from the same block, never longer than the engine allows.
- **Position:** an ST-01 position: block id, offset in that block's text
  (UTF-16), page and section.
- **Speed:** a multiple of the engine's normal speed: 1.0x is the engine's
  normal reading speed.

## 4. Requirements

### 4.1 Chunks

- The spoken text from the start position to the end of the scope is cut
  into chunks that each end at a sentence end, and never in the middle of a
  word.
- A chunk is at most 400 characters (well under the engine limit; Android
  allows about 4,000). A sentence longer than that is cut at a comma,
  semicolon or colon, or else at a space.
- A chunk never spans two blocks: a heading and the paragraph after it are
  separate chunks, so the engine pauses naturally between them.
- Chunks are made as reading goes, a few ahead, from the text chunk files
  (ST-10's `chunks/NNNN.json`), off the screen thread. The whole document is
  never read into memory, and a 1,000-page document starts as fast as a
  short one.
- Each chunk knows its block, its start and end offset, its page and its
  section.

### 4.2 No gaps

- The next chunk is given to the engine before the current one ends (the
  engine queues it), so reading flows from chunk to chunk.
- Between two chunks there is no gap longer than the pause the engine makes
  at a sentence end anyway.

### 4.3 The current position

- While reading, the position is updated **at least at the start of every
  sentence**. Where the engine reports words (Android 8 and later, iOS), it
  follows the words.
- The position is shown in the listening bar as "Page 12 of 120" (with
  "about" or "virtual" pages as in ST-10) and the section name.
- Paused or stopped, the position is the start of the sentence being read,
  so resume repeats at most that one sentence (PRD: "within one sentence").

### 4.4 Start, pause, resume, stop

- **Play** starts at the start of the kept scope (ST-11's resolved start;
  the whole document when none is kept). The preview's text jumps there, as
  it does in ST-11.
- **Pause** stops the speech at once; **Resume** starts again at the start
  of the sentence that was being read.
- **Stop** ends playback; the next Play starts at the scope's start again.
- **Start from a position:** playback can be started from any ST-01
  position (block and offset). A position in the middle of a sentence
  starts at that sentence's start. This is what ST-14 and ST-16 call.
- **End of the scope:** after the last block of the scope (ST-11's end block,
  or the document's end), playback stops and says so ("Finished pages 10 to
  25." or "Finished."), with "Play again".
- Only one thing speaks at a time: playing stops a voice sample (ST-12),
  and a sample stops playback.

### 4.5 Speed

- Steps: 0.5x, 0.75x, 1.0x, 1.25x, 1.5x, 1.75x, 2.0x (PRD 8.7). Shown as
  "1.25x" in the voice row, as in the mockup, and in the listening bar.
- Changing the speed while reading takes effect from the current sentence
  (it is read again at the new speed).
- The last speed is kept on the phone and used for every document; it is the
  same after a restart. The first speed is 1.0x.
- 1.0x is the engine's normal speed, on Android and iOS. The steps sound
  evenly spaced (checked by ear on the Nord, 4.8).

### 4.6 Pages with no text

- When reading reaches a page with no spoken text (an image-only page, or
  a page of only headers and footers), it goes on to the next page with
  text and tells the user: "Page 7 has no text. Skipped." (or "Pages 7 to
  9 have no text. Skipped."). The message is shown in the listening bar and
  read by screen readers; reading does not stop for it.
- When playback starts at such a page, ST-11 already moves the start; the
  same message is shown.

### 4.7 The listening bar (Q1)

Until the player (ST-14), the preview has a plain bar for listening:

- The preview's button "Play" (or the scope's label from ST-11, for example
  "Play pages 4 to 5"), above the voice row.
- While playing: Pause / Resume, Stop, the speed, "Page X of N" and the
  section name, and the skipped-page message (4.6).
- The text being read is kept on screen in the preview: the list follows
  the current block, unless the user has scrolled away (then a "Back to
  where it's reading" button appears).
- Leaving the preview (Back, another tab) stops playback (Q3).

### 4.8 The voice

- Reading uses the document voice (ST-12, 4.4 and 4.5). If it is missing,
  the automatic choice is used, as the voice row already says.
- One voice for the whole document (ST-12).

## 5. Edge cases

- **Very long sentence** (a legal clause, a table read as one line): cut as
  in 4.1; the position still moves at each piece.
- **A block with no sentence end** (a list item, a heading): the block is one
  sentence, or cut at 400 characters.
- **Hindi and mixed text:** `।` ends a sentence; Latin abbreviations such as
  "e.g." or "Dr." are not treated as sentence ends where they are clearly
  abbreviations (a short list; mistakes only make a chunk shorter).
- **The engine fails while reading** (it crashes, or a network voice loses
  the internet): playback stops at the current sentence and says "Reading
  stopped. Try again." (or "Needs internet. Try again when you're online."
  for a network voice). Play starts again at that sentence.
- **The voice disappears while reading:** as above; the next Play uses the
  automatic choice (ST-12 4.6).
- **A scope of one sentence:** plays it and finishes.
- **Speed changed many times quickly:** only the last change counts.
- **Another app plays sound, or a call comes in:** ST-15. In ST-13 the
  phone's own behaviour applies; no crash and the position is kept.
- **Pasted text and TXT:** the same as other documents, with virtual pages.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Chunking (unit tests): sentence ends, `।`, abbreviations, long sentences, block borders, scope end | Every chunk ends at a sentence end or a cut point in 4.1; ≤ 400 characters; concatenated chunks equal the spoken text exactly |
| Positions (unit tests, fake engine) | Updated at every sentence start; block, offset, page and section right; pause and resume repeat at most one sentence |
| Scope (unit tests) | Each ST-11 scope kind starts at its resolved start and stops after its end block |
| Pages with no text | Skipped with the message, at the start and in the middle |
| Speed | All 7 steps; kept after a restart; a change applies from the current sentence |
| Gaps, Nord | Next chunk starts ≤ 150 ms after the previous ends (engine events), over a 10-page document |
| Start, Nord | Speech starts < 1 s after Play (voice already loaded); a 1,000-page document starts as fast as a 10-page one |
| No freezing, Nord | No dropped frames while reading and scrolling the preview (profile mode) |
| Accessibility (ST-08 set), both themes, 200% text | Pass on the listening bar |
| ST-08 to ST-12 tests and goldens | Still pass (preview goldens updated for the play button and speed) |

## 7. Errors

The lines in 4.6 and 5. Engine errors are never shown raw; they become one
of those messages.

## 8. Acceptance criteria

1. Text is fed to the native engine in sentence-aligned chunks, with no
   audible gaps between chunks (4.1, 4.2).
2. The current position (block, character offset, page, section) is updated
   at least every sentence (4.3).
3. Playback can start from any ST-01 position and stops at the end of the
   scope (4.4).
4. Speed is adjustable from 0.5x to 2.0x (4.5).
5. Pages with no text are skipped, and the user is told (4.6).
6. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | How does the user start listening before the player (ST-14) exists? | A plain **listening bar in the preview** (4.7): Play, Pause/Resume, Stop, speed, page and section. ST-14 adds the player screen and the bar opens it. Without some control, ST-13 can't be checked by hand. |
| Q2 | How big is a chunk? | **One sentence, or short sentences joined up to 400 characters, within one block.** Small chunks keep the position exact and start fast; joining short ones keeps the engine's sentence rhythm. |
| Q3 | Does playback go on when the user leaves the preview? | **No, it stops** until the player (ST-14) and the library (ST-18) give it a home. Back from the preview still drops the import (ST-10), so there is nothing left to play. |
| Q4 | Background, before ST-15? | **Pause when the app goes to the background**, on both platforms. Android would keep speaking but iOS would not; half-working background is worse than none. ST-15 does it properly. |
| Q5 | Is the speed per document or for the app? | **For the app** (the last speed used), as PRD 8.7 asks for one default speed. A per-document speed can come with the library if people want it. |
