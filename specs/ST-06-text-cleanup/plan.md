# ST-06 · Text cleanup: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-03 |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | [tasks.md](tasks.md) |

## 1. Approach in one paragraph

Like ST-05, everything is decided on **pending blocks**, before their chunk is sent. `PendingBlock` gains a settable `role` (default `body`), and `ChunkAssembler` writes it into the block. The **margin classifier** (new, in the core, pure Dart) judges a whole chunk's pages at once, just before the chunk is sent: when the first page of the next chunk is about to be added, or at the end. It sees those up to 20 pages plus every page before them, which is enough to tell repeated header text from one-off text. **Hyphen joining** is a pure text function used where a PDF block joins its lines, plus a small step between pages. **References** are marked by `ChunkAssembler` itself, which already knows the open sections. TXT marks page-number lines in its paginator.

## 2. Library choice

Nothing new.

## 3. Package layout

```
packages/shravya_extract_core/
  lib/src/chunking.dart            PendingBlock.role (settable); reference role from open sections;
                                   a marked block with a role other than body starts no section
  lib/src/sections.dart            SectionTracker: is a references section open?
  lib/src/margins.dart             NEW: MarginClassifier (headers, footers, page numbers)
  lib/src/text/hyphens.dart        NEW: joinLines, joinAcrossPages, isPageNumber
  lib/corpus.dart                  + role scoring (per checked page)

packages/shravya_extract/          PDF: LayoutBlock.text uses joinLines; margin facts per block;
                                   classify each chunk before it is sent; hyphen across pages
packages/shravya_extract_txt/      page-number paragraphs get role pageNumber
packages/shravya_extract_docx/     nothing new (references through ChunkAssembler); version bump

corpus/cleanup/pdf/<file>.json     NEW: expected roles and hyphen joins on the checked pages
```

## 4. Key design

### 4.1 Roles on pending blocks (spec 4.1)

- `PendingBlock` gets `BlockRole role = BlockRole.body`, settable. `ChunkAssembler` copies it into the block (today it always writes `body`).
- **A flagged block never starts a section:** when a block's role is not `body`, `ChunkAssembler` ignores its `startsSection` mark. The PDF extractor also never flags a block that ST-05 marked as a heading (spec 4.2), so the two never clash.
- **References (spec 4.5):** `SectionTracker` reports whether the deepest open section, or one of its parents, has a references title (`References`, `Bibliography`, `Works Cited`, `Literature Cited`, any case, numbering ignored). While one is open, `ChunkAssembler` gives every body block after the section's heading `role: reference`. The heading keeps `body`. This works the same for PDF and DOCX, with no extractor change.

### 4.2 Margin classifier (spec 4.2, 4.3, Q1)

`MarginClassifier` in `core/lib/src/margins.dart` takes, for each page, the margin blocks' facts: text, top or bottom margin (from `StyledBlock.inMargin` and its position), page index. It keeps, for every **key** (text in lower case, letters and digits only, digits replaced by `#`, as ST-05), the pages where it was seen, top and bottom separately.

`classify(pages)` is called for a chunk's pages (just before the chunk is sent), and returns a role for each block of those pages:
1. **Page number:** a margin block that is only a page number (`isPageNumber`: `12`, `Page 12`, `page 12 of 120`, `12 / 120`, `- 12 -`, `[12]`, roman numerals, Devanagari digits) is `pageNumber`.
2. **Header or footer:** a margin block whose key is in that same margin on at least 3 pages seen so far (this chunk included), **and** on at least half the pages of its stretch (from its first to its last page). If a key fails on all pages but passes on odd pages only, or on even pages only, it counts (alternating left and right headers).
3. Otherwise `body`.

Chunk by chunk, each decision sees at least the rest of its chunk ahead, and every page behind. A header that first appears late in a chunk and repeats only in the next chunk can be missed on its first page or two; the report measures this.

The PDF extractor skips any block that ST-05 marked as a section heading.

### 4.3 Hyphens (spec 4.4, Q2)

`joinLines(List<String> lines)` in `core/lib/src/text/hyphens.dart`:
- A line ending in a letter plus `-`, followed by a line starting with a lower-case letter, joins with no hyphen and no space; but if the part before the hyphen is a single letter ("e-"), the hyphen stays and no space is added.
- A line ending in a letter plus `-`, followed by a line starting with a capital or a digit, joins with the hyphen kept and no space ("non-English", "COVID-19").
- A soft hyphen (U+00AD) at a line end is removed, and the lines join with no space.
- Otherwise lines join with a space, as today.

`LayoutBlock.text` uses it instead of joining lines with spaces. Table rows (their own cell joining) are not touched.

`joinAcrossPages(lastText, nextText)` handles a page break: if the last block of a page ends in a line-end hyphen (as above) and the next page's first **body** block starts with a lower-case letter, the rest of the word (up to the first space) moves back: the hyphen is removed (or kept, by the same rules), the word fragment is appended, and it is cut from the next block. If the next block is then empty, it is dropped. The PDF extractor already looks at the page before when it adds a page (for `continues`); this step goes there, before `continues` is decided, so `continues` sees the final text.

### 4.4 TXT page numbers (spec 4.3, Q4)

In the TXT paginator, a paragraph that is only a page number (`isPageNumber`) gets `role: pageNumber`, carried on the paragraph-end item like a chapter line (ST-05). It is never a chapter line.

### 4.5 Versions and report

- Versions: PDF 0.9.0 to 0.10.0, DOCX 0.2.0 to 0.3.0 (reference role), TXT 0.2.0 to 0.3.0.
- Each result reports how many blocks got each role.

## 5. Test and measurement plan, mapped to the spec's acceptance criteria

| Spec acceptance criterion | How it is checked |
|---|---|
| 1. Headers and footers | Core unit tests for `MarginClassifier` on synthetic pages: every page, all pages but the first, chapter-changing headers, alternating left/right, a one-off margin note (stays body), a short document. PDF fixture with a running header and footer (CI). Corpus recall and precision. |
| 2. Page numbers | `isPageNumber` table test (every form, Devanagari, not "2024 Annual Report"); PDF fixture (CI); TXT fixture with "Page 12" lines. |
| 3. Text kept | Tests check flagged blocks still hold their text; corpus text completeness unchanged. |
| 4. Hyphens | `joinLines` and `joinAcrossPages` table tests; PDF fixture with a split word, also across a page (CI); corpus hyphen list. |
| 5. References | Core test through `ChunkAssembler`; DOCX fixture with a References heading; corpus papers (their References sections). |
| 6. Before sending, no section from a flagged block | A recording-sink test: roles in each chunk equal the final ones; a header that looks like a heading starts no section. |
| 7. Corpus thresholds | The PDF corpus report gets a "Cleanup" part scored against `corpus/cleanup/pdf/`. |
| 8. Performance | PC timing against ST-05's version on the bench files (as in ST-05); a Nord run if the PC shows more than 5% (your call). |
| 9. Validation, Linux and macOS | Validation on in every test and report; the CI `compare` job (text, now with roles in the dump). |

## 6. Corpus

- **Expected roles:** for each of the 32 checked PDF pages, the margin blocks and their expected role, and every line-end hyphen with its expected result, in `corpus/cleanup/pdf/<file>.json`.
- **Drafted, then checked by hand:** CI dumps each checked page's blocks with their position (top margin, bottom margin, body) and draft role, plus the page rendered as an image (`pdftoppm`, already used for ground-truth drafts). I check each draft against the image, block by block.

## 7. Dependencies

None new.

## 8. Risks

| # | Risk | Mitigation |
|---|---|---|
| 1 | Body text wrongly flagged (lost from speech) | Only margin blocks are ever flagged, they must repeat (or be only a page number), and precision is gated at 98%. |
| 2 | A header first seen late in a chunk is missed on its first pages | Measured; most headers repeat from early on. |
| 3 | "wellknown" from a split compound | Accepted (spec Q2). |
| 4 | Moving a word fragment across pages breaks `continues` or validation | Done before `continues` is decided; ST-01 validation in every test. |
| 5 | Changing PDF text (hyphens) changes the ST-02 corpus scores | Ground truth was hand-written from the pages as people read them (joined words), so completeness should rise or stay. Checked in the report. |
| 6 | Linux and macOS differ (fonts not embedded) | Roles depend on position and repetition, not on fonts; text stays gated by `compare`. |

## 9. Out of this plan

- Speaking or skipping by role (ST-13), the user setting (ST-14).
- Footnotes (spec Q5), contents pages, tables.
