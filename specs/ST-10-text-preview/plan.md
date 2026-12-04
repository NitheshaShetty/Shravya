# ST-10 · Extracted text preview: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-04 |
| **Status** | Plan approved, 2026-12-04 |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

A new **preview screen** in the Home tab opens when ST-09's reading ends.
It reads the map (`manifest.json`) once, and the text chunks only as the user
scrolls, through a small **chunk cache** that keeps a few chunks in memory.
The list has **one item per page**. Each page item shows its page label and
its blocks, built only when it comes near the screen. A **list package that
can jump to an item** keeps the reading place when skipped text is hidden or
shown, and later lets ST-11 jump to a page. The header facts come from the
map. The spoken-word count for the listening time is counted while reading
(ST-09's sink sees every chunk), so the preview never reads the whole
document. "Start listening from here" writes an ST-01 position to
`start.json` in the import folder.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Long list of pages with very different heights; jump to page N; keep a paragraph in place | **`super_sliver_list`** (pure Dart, MIT) | Flutter's own list can only guess where far items are, so jumping and the scroll bar drift on 2,000 pages. This package estimates and corrects item sizes and has `jumpToItem`. Fallback: Flutter's list, jumping by page with a key; less exact. |
| Everything else | What the app has: Riverpod, go_router, the tokens, the string file | No other new packages. |

## 3. Key design

### 3.1 Files (spec 4.5)

In the ST-09 import folder:

```
imports/<documentId>/
  source.pdf, manifest.json, chunks/0001.json ...   (ST-09)
  start.json                                        (new: the start point)
```

`start.json` is an ST-01 `Position` (block, offset 0, page, section,
fingerprint from the map, `updatedAt`). It is checked against the ST-01
schema in a test. It goes when the folder goes (Back, as in ST-09).

### 3.2 Counting spoken words (spec 4.2, Q2)

`StoreSink` (ST-09) already handles every chunk. It now also adds up the
words of `body` blocks. The count goes into `ImportReady`. Listening time:

```
minutes = spokenWords / 150        (ListeningTime.wordsPerMinute)
```

rounded as spec 4.2 says, in one function with unit tests.

### 3.3 Loading the text (spec 4.3, 5)

- `PreviewDocument`: the map, plus `blocksFor(page)` → the blocks of a page.
- `ChunkCache`: reads `chunks/NNNN.json` (page p is in chunk
  `(p - 1) ~/ chunkPages + 1`). Keeps the last **4 chunks** (80 pages) in
  memory and forgets older ones. Reading and decoding run off the screen
  thread (`compute`), so scrolling never waits on a file.
- While a chunk loads, its pages show a light placeholder of about the
  right height (from `blockCount` in the map).
- A missing or broken chunk: its pages show "This part couldn't be shown".
- Blocks over 2,000 characters are drawn as several text pieces (spec 5).

### 3.4 The screen (spec 4.1 to 4.5)

```
AppBar: back, title
Header: "120 pages · 5 sections · approx. 3 h 10 min"
        "Starts at page 42" (when a start point is set)
        skipped-pages note (ST-09), when there is one
Switch: Show skipped text
List:   [Page 1 label, blocks...] [Page 2 label, blocks...] ...
```

- Route `/home/preview` on the Home tab's stack. Ready replaces the import
  screen with the preview (so Back goes Home, dropping the import).
- Header and switch scroll away with the text (they are the list's first
  items), so the text gets the whole screen.
- Page labels by `pageKind`: PDF "Page 12" or "Page 12 (printed 4)" when the
  map has a label; DOCX "Page 12 (approx.)"; TXT "Virtual page 12".
- Block styles: heading (bigger, bold), paragraph, list item (bullet), table
  row (plain line), caption (small). Skipped blocks: muted colour and a small
  role label.
- **Show skipped text:** before switching, note the block at the top of the
  screen; after, jump to its page and then to the block (`jumpToItem`, then
  `ensureVisible`).
- **Start listening from here:** tap → bottom sheet (first 120 characters of
  the paragraph, its page label, the two buttons). Choosing writes
  `start.json`, updates the state and marks the paragraph "Starts here".

### 3.5 State

`PreviewController` (Riverpod) holds: the document, show-skipped (default
on), and the start point. The ST-09 `ImportController` stays the owner of the
folder; the preview reads it from the `ImportReady` state. When the import is
dropped, the preview closes (as the import screen does).

### 3.6 Interfaces for tests

- `PreviewDocument` can be built from a map and a list of chunks in memory,
  so widget tests need no files.
- Real files are tested with the corpus: a PDF, a DOCX, a TXT read by ST-09,
  then opened in the preview.

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Title, pages (approx./virtual), sections, time | Unit tests: header text for PDF, DOCX, TXT, pasted, no sections; listening time rounding; spoken words counted in the sink (corpus files) |
| 2 | Smooth, lazy | Unit tests: the chunk cache reads only nearby chunks and keeps at most 4. On the Nord, profile build: first page < 1 s, frame times while flinging through the largest corpus document (95% < 16 ms), memory (< 150 MB extra), with a small `integration_test` that records the timeline |
| 3 | Skipped text marked and switchable | Widget tests: labels and muted style; switch hides them; the same paragraph stays at the top |
| 4 | Start listening from here | Widget tests: tap → sheet → choice → marker and "Starts at page N"; skipped blocks can't be chosen; `start.json` passes the ST-01 position schema |
| 5 | Section 6 checks, Android; iOS compiles | All above; accessibility tests (ST-08 set) on the preview and the sheet, both themes, 200% text; goldens of the preview in both themes. iOS with the ST-08 run after 2027-01-01 |

## 5. CI

No workflow changes. One push with new goldens (made by a hand-started
`update-goldens` run, as in ST-09), asked first. Linux only.

## 6. Dependencies

New in `app/`: `super_sliver_list`. No change under `packages/`.

## 7. Risks

| Risk | What we do |
|---|---|
| `super_sliver_list` doesn't build with Flutter 3.50 | Fall back to Flutter's list (2); jumps by page are less exact, which ST-10 can live with. |
| Very long TXT paragraphs make slow frames | Pieces of 2,000 characters (3.3); measured on the Nord. |
| Memory grows on huge documents | 4-chunk cache; measured on the Nord. |
| Ready → preview changes ST-09's flow and goldens | ST-09 tests are updated (Ready now opens the preview); the Ready golden is replaced by the preview's. |

## 8. Out of this plan

Section list, page entry and page ranges (ST-11); speech (ST-13); changing
what is skipped (Q4); keeping documents (ST-18).
