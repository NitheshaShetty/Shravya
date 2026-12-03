# ST-01 · Document map and position model contract: Spec

| | |
|---|---|
| **Story** | [ST-01](../../docs/story.md#st-01--document-map-and-position-model-contract) |
| **PRD** | 8.3, 8.6, 8.7.1 (Position model, Page definition, Edge cases), 11 (Performance) |
| **Status** | Done, 2026-11-29 (spec approved, including on-device extraction, section 9) |
| **Next** | [plan.md](plan.md), [tasks.md](tasks.md) (with verification) |

## 1. Why

Almost every later story reads or writes the same three things:

- **What is in the document:** text, pages and sections.
- **Where the listener is:** a position.
- **What the listener chose to hear:** a scope.

If extraction, preview, Start from, the speech engine, resume and sync each invent their own shapes, they will disagree about what "page 42" or "the start of Chapter 3" means. ST-01 fixes these shapes once, before any of them is built.

Native speech has no audio timeline (PRD 8.7.1, Position model). Positions must therefore point into the **text**, not at a time in seconds.

## 2. Scope

**In scope**
1. The **document map**: the extracted, structured content of one document.
2. The **position**: one point in a document.
3. The **listening scope**: what part of a document to play.
4. The rules for **resolving** a scope or a saved position into a concrete starting point and end point.
5. Validation rules, versioning rules, and example documents.
6. A decision on PRD Open Question 6: where extraction runs (see section 9).

**Out of scope**
- How extraction works (ST-02 to ST-06), and how the speech engine consumes the map (ST-13).
- Storage, the database and sync transport (ST-23), and the API (ST-21). This spec defines the shapes that get stored or sent, not where or how.
- Stored-audio segments for cloud voices (Phase 3). The position leaves room for a time offset, nothing more.

## 3. Terms

| Term | Meaning |
|---|---|
| **Block** | The smallest unit of text the app reasons about: a paragraph, heading, list item, table row or caption. It is always on exactly one page. |
| **Page** | A numbered slice of the document. It is a real PDF page, an approximate DOCX page, or a virtual TXT page. |
| **Section** | A heading-led part of the document, such as a chapter or sub-section. Sections can nest up to 3 levels. |
| **Position** | A point inside a block: the block plus a character offset into it. |
| **Scope** | The listener's choice: the whole document, start from somewhere, one section only, or a page range. |

## 4. Document map: requirements

### 4.1 Document-level information

The map must record:

| Field | Requirement |
|---|---|
| Schema version | Present on every map (see section 7). |
| Document ID | A stable ID for the library item. It does not change when the document is re-extracted. |
| Content fingerprint | A hash of the source file. It changes whenever the content changes, and is used to detect re-extraction (section 6.3). |
| Source | Original file name, format (`pdf`, `docx`, `txt`, `pasted`) and size in bytes. |
| Title | Taken from document metadata, else the first heading, else the file name. Editable later by rename (ST-18). |
| Language | The detected main language as a BCP 47 tag (for example `en-IN`), or `unknown`. |
| Extractor | The name and version of the extractor that produced the map, so maps can be regenerated when the extractor improves. |
| Created at | A timestamp. |
| Totals | Page count, section count and word count. Listening-time estimates are calculated from the word count; they are not stored. |
| Has sections | True or false. When it is false, the UI hides the section picker (PRD 8.7.1, fallback). |
| Page kind | `pdf`, `approximate` or `virtual`. The same for the whole document. |

### 4.2 Pages

- Pages are numbered **1 to N**, with no gaps. This number is what the user types into "Go to page".
- Each page records:
  - **Label:** the printed page label where one is known (for example `iv` or `4`), else none. This supports "PDF page 12 (printed page 4)".
  - **Has text:** false for pages with no blocks at all.
  - **Content** (since 1.1, optional): `text` (has readable text: blocks with role body or reference), `pictureOnly` (no readable text, but a picture) or `blank`. Playback uses it to skip pages with nothing to read (PRD 8.7.1 edge case). A page with only a page number has text but `content` other than `text`.
  - **Its blocks:** which blocks it holds, as a contiguous range in reading order.
- A page with no text still exists in the list, so that page numbers stay aligned with the PDF viewer.

### 4.3 Blocks

- Blocks are kept in **reading order**. The order is the playback order.
- Each block records:
  - **ID:** unique within the map.
  - **Kind:** `heading`, `paragraph`, `listItem`, `tableRow` or `caption`.
  - **Text:** plain text with whitespace normalised. It contains no markup.
  - **Page:** exactly one page number.
  - **Section:** the deepest section that contains the block, or none when the document has no sections.
  - **Role:** `body`, `header`, `footer`, `pageNumber` or `reference`. Every role except `body` is **excluded from speech by default**. The block is still kept, so that the user can turn exclusion off (PRD 8.3, ST-06).
  - **Continues:** true when the block is the first half of a paragraph that was split at a page boundary. The speech engine then reads straight on, with no pause.
- **A paragraph that crosses a page boundary is split into two blocks.** This keeps the rule "one block, one page", which makes "start at page 42" exact.
- A block must not be empty after whitespace is normalised.

### 4.4 Sections

- Each section records:
  - **ID**
  - **Title**
  - **Level:** 1 to 3.
  - **Parent:** the containing section, or none for a top-level section.
  - **Start block:** always a `heading` block where the document has one.
  - **Start page.**
- Sections are listed in document order. Each one ends where the next section at the same level or higher begins, or at the end of the document. End points are derived, not stored, so they can never disagree with the blocks.
- When a document has no detectable sections, the section list is empty and "has sections" is false.

### 4.5 Size and performance

- The format must support documents of **at least 1,000 pages and 500,000 words**.
- A consumer must be able to read **one page, or a range of pages, without loading the whole document's text** (PRD 11: long documents must not be loaded fully into memory). The plan decides how. For example, text could be stored separately from structure, or in chunks of pages.

## 5. Position: requirements

A position must record:

| Field | Requirement |
|---|---|
| Schema version | Present on every position. |
| Document ID | Which document the position belongs to. |
| Content fingerprint | The fingerprint of the map the position was taken against. |
| Block ID | The block being read. |
| Character offset | The offset into that block's text, counted in **UTF-16 code units**. This matches what the Android and iOS speech engines report, so no conversion is needed. It is 0 at the start of the block. |
| Page | The block's page. This is redundant, but kept so that a position can still be shown and recovered if the block disappears (section 6.3). |
| Section | The block's section. It is redundant for the same reason. |
| Time offset | Optional. Milliseconds into stored audio. It is present only when generated audio exists (Phase 3). |
| Updated at | When the position was saved. Sync uses it to decide which saved position wins (ST-23). |

- A position always points at the **start of a sentence**. Saving mid-sentence rounds back to the start of that sentence. This meets "restored to within one sentence" (PRD 8.7.1).
- A position must never point at an excluded block. If it would, it moves forward to the next spoken block.

## 6. Scope and resolution

### 6.1 Scope kinds

| Kind | Defined by | Plays |
|---|---|---|
| `whole` | – | From the saved position, else from the start, to the end of the document. |
| `startFrom` | One target: a section, a page, or a block (from "Start listening from here" on a tapped paragraph) | From the target to the end of the document. Earlier content stays reachable through navigation. |
| `sectionOnly` | A section | From the start of the section to its end, including its sub-sections. Then stops. |
| `pageRange` | A start page and an end page | From the first spoken block on the start page to the last spoken block on the end page. Then stops. |

The scope is saved with the library item and restored when the item is reopened (PRD 8.7.1).

### 6.2 Resolving a scope

A scope always resolves to a **start position** and an optional **end boundary**.

| Case | Rule |
|---|---|
| Page target | Start at the first spoken block on that page. If the page has no spoken block (image-only, or entirely excluded), move forward to the next page that has one, and report the skip so the UI can tell the user. |
| Section target | Start at the section's start block. If that block is excluded, start at the next spoken block. |
| Page in the middle of a section | Start at the page, and report the section it falls in (PRD 8.7.1 edge case). |
| Invalid input | Page below 1 or above N, start page after end page, unknown section or block: **reject** with an error that states the valid range ("1 to 120"). Never clamp silently. |
| Exclusions inside a range | Excluded blocks are skipped. The range's boundaries do not change. |

### 6.3 Restoring a saved position after re-extraction

When a saved position's fingerprint differs from the current map's (the document was re-extracted or edited, PRD 8.7.1 edge case), resolve in this order and use the first that succeeds:

1. The same block ID exists, and its text is unchanged up to the offset: use it as it is.
2. Otherwise, the same page number exists: use the first spoken block on that page.
3. Otherwise, the same section ID exists: use its start.
4. Otherwise, use the start of the document.

Whenever the result is not step 1, flag that the position **moved**, so the UI can tell the user.

## 7. Versioning

- Maps, positions and scopes each carry a schema version (`major.minor`).
- **Minor** changes only add optional fields. Old readers ignore fields they don't know.
- **Major** changes need a migration, or a re-extraction from the source file. A reader must refuse a major version it does not know, with a clear error. It must not guess.

**Changes**

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-11-29 | First version. |
| 1.1 | 2026-12-03 | Optional page `content` (`text`, `pictureOnly`, `blank`), added by ST-07. New rule `page.contentMismatch`: `content: text` needs a block on the page. |

## 8. Acceptance criteria

1. Written schemas exist for the document map, position and scope, covering every requirement in sections 4 to 6.
2. Hand-written example files exist and pass validation for:
   - **PDF:** about 8 pages, with a cover and a roman-numeral preface (so labels differ from page numbers), 2 chapters with one sub-section, a paragraph split across pages, an image-only page, and a repeated running header.
   - **DOCX:** Heading 1 and Heading 2 sections, approximate pages, and a table.
   - **TXT:** no sections, virtual pages.
   - **Positions and scopes** for each of the above, including a position that has to "move" after re-extraction.
3. Each of these deliberately broken examples fails validation with a clear message: a page number of 0, a gap in page numbers, a block on a page that doesn't exist, a block pointing at an unknown section, a section level of 4, an empty block, an unknown major version, and a page range whose start is after its end.
4. The resolution rules in section 6 are written as worked examples against the sample files, with the input and the expected start and end, covering every row of the 6.2 table and every step of 6.3. These examples become the test cases in ST-13 and ST-17.
5. The decision on Open Question 6 is recorded in `docs/decisions/` and linked from the PRD's open questions.

## 9. Decision needed: where extraction runs (PRD Open Question 6)

**Recommendation: extract on the device for the MVP, behind an interface that lets a server extractor be added later.**

| | On the device | On a server |
|---|---|---|
| Privacy | The document never leaves the phone. This matches PRD 10: prefer native processing and minimise uploads. | Every document is uploaded, which must be disclosed. |
| Works offline | Yes. | No. |
| Cost | No server compute. | Compute and storage for every document. |
| Extraction quality | Limited by the PDF libraries available to Flutter. Complex layouts are the risk. | Mature server libraries are available. |
| Large files | Bounded by phone memory, so extraction has to stream. | Easier. |
| Backend needed to start | No. Epic B can ship before Epic C. | Yes. |

Because the map format is the same either way, a server extractor can be added later for difficult PDFs, or for OCR in Phase 3+, with no change to any other story. ST-02's plan must prove on-device PDF quality on real, messy PDFs early. If it falls short, we revisit this decision then.

## 10. Open questions

| # | Question | Proposed answer |
|---|---|---|
| Q1 | Does the map need a stable block ID across re-extractions? | No. The fingerprint check and the fallback steps in 6.3 handle changes. Stable IDs would tie us to a single extractor. |
| Q2 | Should table rows be spoken, and if so how? | Decide in ST-03. The map supports the `tableRow` kind either way. |
| Q3 | Should a mixed-language document carry a language per block? | Not in v1. Add an optional language per block in a later minor version when language support improves (Phase 2). |
| Q4 | Should the schema language be JSON Schema, Dart classes, or both? | This belongs to the plan, not the spec. |
