# ST-11 · Start from section, page or range: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-04 |
| **Status** | Plan approved, 2026-12-04 |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

ST-01 already has everything the logic needs: the four **scope kinds**
(`Scope`), their checks (`validateScope`) and the **resolver**
(`resolveScope`), which turns a scope into a start position and an end
block, moving past pages with no text. ST-11 adds the screen parts on top.
A **"Start from" card** in the preview builds a scope from what the user
picks or types. A small **page-input check** gives the spec's messages
before anything is resolved. When the input is valid, the card resolves the
scope (to show the hint, or to disable the button when there is nothing to
read). Pressing the button keeps the scope in **`scope.json`** in the import
folder (it replaces ST-10's `start.json`), shows it under the header, marks
the start and end blocks, and jumps the text to the start with the list's
`jumpToItem`, as ST-10 planned.

## 2. Library choices

| Need | Choice | Why |
|---|---|---|
| Scope kinds, checks, resolving, schema | **`shravya_contracts`** (ST-01) | Already tested against the ST-01 rules. No change to the package. |
| Full section list (899 rows) | Flutter's `ListView.builder` | Rows all have the same height, so the built-in list is fast and exact. |
| Everything else | What the app has: Riverpod, go_router, `super_sliver_list`, the tokens, the string file | No new packages. |

## 3. Key design

### 3.1 Files (spec Q3)

```
imports/<documentId>/
  source.pdf, manifest.json, chunks/...   (ST-09)
  scope.json                               (new: the chosen scope, ST-01 schema)
```

`start.json` (ST-10) goes. A paragraph tapped with "Start listening from
here" is now kept as a scope too: `startFrom` with a block target. No
existing data needs moving: import folders don't outlive the session until
ST-18.

### 3.2 Reading text for the resolver

The resolver reads blocks through ST-01's `ChunkSource` (`blocksForPage`,
`block`). A new **`PreviewChunkSource`** wraps ST-10's `PreviewDocument`:
it asks the chunk cache for a chunk and waits for it (a new
`ChunkCache.load(n)` that returns the chunk once read). So resolving a
scope reads only the chunks it needs, through the same 4-chunk cache.

### 3.3 Page input (spec 4.3)

One pure function, unit-tested for every case in spec section 6:

```
checkPages(start: "42", end: "70" or null, pageCount: 120)
  -> ok (42, 70) | empty | startInvalid ("Enter a page from 1 to 120")
                 | endInvalid ("Enter an end page from 42 to 120")
```

Only whole numbers count ("4.5", "4a", " 4" trimmed is fine). Empty shows
no message until the user has typed (spec 5).

### 3.4 Section facts

- **Section end page** (for "Play pages 42 to 70" and the default end page):
  the page of the last block before the next section at the same or a
  higher level starts; the last page when there is none. Worked out from the
  map only (section start blocks and pages), no text needed.
- **Section label:** the title as the map has it ("3. Pricing"); the
  button and the scope line use the same title.

### 3.5 The card (spec 4.1 to 4.5)

```
Start from
[ Section | Page ]                      (tabs; Section hidden with no sections)

Section tab:  3. Pricing          p. 42  (up to 5 rows: the chosen one and
                Pricing tiers     p. 45   the ones after it; levels 2-3
              4. Roadmap          p. 71   indented)
              All sections (899)  >
Page tab:     Start at page [ 42 ]   Page 1 to 120
              In 3. Pricing · PDF page 42 (printed 30)

[x] Play only this section, then stop   /   [x] Stop at page [ 70 ]

[ Start from Pricing ]  /  [ Play pages 42 to 70 ]
```

- **All sections** opens a full-screen list on the Home tab's stack
  (`/home/preview/sections`). Tapping a row selects it and goes back.
- The card's state (tab, chosen section, typed pages, stop on or off) lives
  in a Riverpod notifier, so the full list and the card share it and tests
  can drive it.
- After the input checks pass, the card resolves the scope (3.2) to show
  "Page 5 has no text to read. Starts at page 6." or to disable the button
  ("Nothing to read in this part."). It resolves again only when the input
  changes, after a short pause (300 ms) while typing.

### 3.6 Choosing (spec 4.4)

- `PreviewController` (ST-10) keeps a `Scope` and its `ResolvedScope` in
  place of the start position. Choosing writes `scope.json`, as ST-10 wrote
  `start.json`: the screen changes at once; a failed write keeps it for the
  session only.
- Markers: "Starts here" on the resolved start block (ST-10's marker), and a
  new "Ends here" tag on the end block.
- The line under the header is built from the scope and the resolved start
  (spec 4.4 wording). "Start from the beginning" sets `whole` and deletes
  `scope.json`.
- **Jump:** `jumpToItem` to the start page, then the ST-10 fine-tune so the
  start block is near the top.

### 3.7 Strings

New entries in `app_en.arb` for every line in spec 4 and 5, with plural and
page-kind variants ("Page 1 to 120", "Page 1 to 34 (approx.)", "Virtual
page 1 to 12").

## 4. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Section and Page options | Widget tests: both tabs; section rows with pages and indents; the short list and "All sections (N)" to the full list and back; page hint with section and printed label |
| 2 | Page input checked, message, button blocked | Unit tests of `checkPages` (below 1, above N, 0, empty, letters, decimals, spaces, start after end, end above N). Widget tests: the message, the marked field, the disabled button |
| 3 | Section only; page range that stops | Unit tests: scope built from the card for each kind, resolved against made-up maps (start, end block, skipped pages, nothing to read); section end page. Widget tests: button labels, "Ends here" marker, scope line |
| 4 | Scope kept and shown | Tests: `scope.json` written, passes the ST-01 scope schema, read back the same; a tapped paragraph now writes a block scope; "Start from the beginning" removes it; the text jumps to the start |
| 5 | No sections: Section hidden | Widget test with a map without sections: Page tab only, the note |
| 6 | Section 6 on Android; iOS compiles | All above; accessibility tests (ST-08 set) on the card, the full list and the messages, both themes, 200% text; goldens of the card (both tabs) in both themes, and the preview golden updated. On the Nord by hand: the LibreOffice guide's 899-section list opens in under 1 s and scrolls smoothly, plus a TalkBack pass (left over from ST-10). iOS in CI |

## 5. CI

No workflow changes. App pushes start the Linux `app` run (free now that the
repo is public). One hand-started `update-goldens` run for the new and
changed goldens, and one hand-started run with `ios: true` at the end, each
asked first.

## 6. Dependencies

No new packages. No change under `packages/`.

## 7. Risks

| Risk | What we do |
|---|---|
| Resolving on every keystroke reads chunks and feels slow | Resolve only after valid input and a 300 ms pause; the cache keeps recent chunks. |
| The card makes the preview header tall, pushing the text down | The card scrolls away with the header (ST-10), and the short section list is capped at 5 rows. |
| Section end pages are wrong when sections start mid-page | Unit tests with sections starting mid-page and at page tops; the end page is a default the user can change. |
| `start.json` removed breaks ST-10 tests | Those tests move to `scope.json` in the same task; behaviour on screen stays the same. |

## 8. Out of this plan

Playing (ST-13), "Go to" and Previous or Next section in the player (ST-14),
"Resume from..." in the library (ST-18), counting usage for the chosen part
(ST-19), typing printed page numbers.
