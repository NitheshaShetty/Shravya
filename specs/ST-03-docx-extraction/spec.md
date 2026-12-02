# ST-03 · DOCX extraction with approximate pages: Spec

| | |
|---|---|
| **Story** | [ST-03](../../docs/story.md#st-03--docx-extraction-with-approximate-pages) |
| **PRD** | 8.2, 8.3, 8.7.1 (Page definition by file type), 10, 11 (Performance) |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md), Done: the document map contract. [ST-02](../ST-02-pdf-extraction/spec.md), Done: the `Extractor` interface, the isolate runner and the corpus tools. |
| **Decision it follows** | [ADR 0001](../../docs/decisions/0001-on-device-extraction.md), confirmed by ST-02: extraction runs on the device. |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |
| **Next** | [plan.md](plan.md) |

## 1. Why

DOCX is a Must-have format (PRD 8.2). Many work documents, proposals and study notes arrive as Word files.

Unlike a PDF, a DOCX file has **no fixed pages**. Word works out the pages when it displays the document, and the result depends on fonts, printer and Word version. The PRD accepts this: DOCX page numbers are **approximate**, labelled as such, and sections are preferred for navigation (PRD 8.7.1).

So the work in this story is different from ST-02:
- **Text** is easy to get exactly right. It is stored as text, in order, with styles.
- **Pages** are the hard part. They have to be estimated well enough that "Go to page 12" lands near where Word shows page 12.

## 2. Scope

**In scope**
1. Turn a `.docx` file into an ST-01 document map, through the same `Extractor` interface as ST-02, unchanged.
2. The document's main text in reading order: paragraphs, headings, list items, table rows and text boxes.
3. **Headings marked from Word's heading styles**, with their level kept, so ST-05 can build sections.
4. **Approximate pages:** explicit page breaks are always respected, and the remaining page boundaries are estimated. `pageKind` is `approximate`.
5. Tables: a decision on how they are read (section 4.4, Q1).
6. Document-level fields: fingerprint, title, language, totals.
7. Streaming: bounded memory, cancellable, progress, and the first pages usable early.
8. A **DOCX corpus** with ground truth and measured results, including how close the estimated pages are to Word's.

**Out of scope**

| Not here | Where | What ST-03 produces instead |
|---|---|---|
| The section list (`sections`, `hasSections: true`) | ST-05 | Heading blocks with their level kept internally. `hasSections: false`. |
| Header, footer and reference roles | ST-06 | Word's headers and footers are not extracted at all (they live in separate parts of the file). Every block has `role: body`. |
| Explaining corrupted, encrypted, empty and image-only files to the user | ST-07 | A typed error or flag only (section 7). |
| Old binary Word files (`.doc`) and `.docm`, `.dotx`, `.odt` | Later, if needed | `.doc` gives the typed error `docx.unsupported`. |
| Reading images, charts and equations aloud | Future phase | Skipped. Equations are counted in the report. |
| Footnotes, endnotes and comments | See Q2 | Not extracted in ST-03. Their count is reported. |

## 3. Terms

| Term | Meaning |
|---|---|
| **Explicit page break** | A break the author inserted: a page break, "page break before" on a paragraph, or a section break that starts a new page. Word always starts a new page there. |
| **Word's last page layout** | When Word saves a file, it records where its own page breaks fell on that computer (`lastRenderedPageBreak`). Google Docs and some other tools don't record them. |
| **Estimated page break** | A page boundary worked out by Shravya, from the amount of text and the page size, font size and margins in the file. |
| **Heading style** | Word's built-in "Title" and "Heading 1" to "Heading 9" styles, or any paragraph style with an outline level. |

## 4. Requirements

### 4.1 Content and reading order

- Text is read from the document body (`word/document.xml`) **in document order**, which is also reading order for Word files.
- **Included:** paragraphs, headings, list items, tables (section 4.4), hyperlink text, and the text of text boxes and shapes. A text box is read right after the paragraph it is anchored to.
- **Tracked changes:** the document is read as if all changes were accepted. Inserted text is kept and deleted text is dropped.
- **Fields** (dates, page references, tables of contents): the text Word last displayed is used, not the field code.
- **Not included:** text formatted as hidden, comments, headers, footers, footnotes and endnotes (Q2), images and their alt text, and equations.
- An automatic **table of contents** is read as ordinary paragraphs, the way it appears on the page. ST-06 may later mark it.

### 4.2 Blocks

- One block per paragraph, list item or table row. Empty paragraphs (used for spacing) produce no block.
- **Kind:**
  - `heading` for paragraphs with a heading style or outline level (section 3). The level (1 to 9, with Title as 0) is kept outside the map, as ST-02 does with block styles, for ST-05 to use.
  - `listItem` for paragraphs with Word list numbering or bullets.
  - `tableRow` for table rows.
  - `paragraph` for everything else.
- **List numbers:** see Q3. Bullets are never spoken.
- Text normalisation is the same as ST-02 (4.3): NFC, ligatures expanded, whitespace collapsed. Tabs and line breaks inside a paragraph become a single space. Non-breaking hyphens and spaces become ordinary ones.

### 4.3 Pages

- `pageKind` is `approximate`. Every page has `label: null`, and the UI shows the page numbers as approximate (PRD 8.7.1).
- Page boundaries are found in this order:
  1. **Explicit page breaks are always respected.** A section break that starts on an odd or even page counts as one break. Shravya does not add Word's blank filler page.
  2. **Word's last page layout is used where the file has it**, because it is Word's own result. This includes breaks that fall in the middle of a paragraph.
  3. **Otherwise pages are estimated** from the text and the file's page size, margins, font sizes, line spacing and paragraph spacing. Tables, headings and list items are estimated using their own styles.
- **A paragraph that crosses a page boundary is split into two blocks**, with `continues: true` on the first (ST-01 4.3). Estimated boundaries prefer the end of a paragraph, and split a paragraph only at the end of a sentence, so the split never falls mid-sentence.
- Pages with only images or nothing on them (for example a cover image) get `hasText: false` and no blocks. They are counted only where an explicit break or Word's layout creates them. The estimator never invents empty pages.
- A document with no text at all still has one page, with `hasText: false`.

### 4.4 Tables (decides ST-01 Q2 for DOCX)

- **Tables are read row by row, top to bottom.** Each row becomes one `tableRow` block, with the cells' text in order, joined by ", ". This matches ST-02 and the ST-01 example map.
- Empty cells are skipped. A cell merged across columns is read once. A cell merged down several rows is read only in its first row.
- **Nested tables** are read in place, inside the cell that holds them, flattened into the outer row's text.
- A table used only for layout (one row or one column) is read as ordinary paragraphs, not table rows.
- In estimated pages a row never splits across pages: it moves whole to the next page. Where Word's own layout splits a row over pages, it is split at the same place, one `tableRow` block per page, with `continues: true` on all but the last part (decided 2026-12-01).

### 4.5 Document-level fields

| Field | Rule |
|---|---|
| Fingerprint | SHA-256 of the file's bytes, as in ST-02. |
| Title | The file's metadata title, if present and meaningful. Otherwise the first paragraph in the "Title" style. Otherwise the file name without its extension (ST-01 4.1). |
| Language | Detected from the text, as in ST-02. Word's own language tags are used only to settle an unclear result. |
| Totals | Page count and word count. Sections are 0 in ST-03. |
| Extractor | `docx` plus its version. |
| Chunk size | `chunkPages` = 20, as in ST-02. |

### 4.6 Performance and resources

The same reference phone and release-build method as ST-02.

| Measure | Budget |
|---|---|
| First 20 pages ready | ≤ 2 s |
| 120-page DOCX (about 60,000 words), whole document | ≤ 10 s |
| Peak extra memory, for any DOCX up to 50 MB | ≤ 150 MB |
| UI, cancel, progress | As ST-02: off the main thread, cancel within 1 s, progress reported as the work goes on |

- Images and other embedded files are never loaded into memory. Only the text parts of the file are read.
- Protection against a "zip bomb" (a small file that expands enormously): reading stops with `docx.tooLarge` when the text parts expand past a set limit.

### 4.7 Interface, privacy and dependencies

- Uses the ST-02 `Extractor` interface and `IsolateExtractor` **unchanged**. New error codes are added to `ExtractionErrors`.
- No network calls (ADR 0001). The CI no-network check from ST-02 covers the new code.
- **Pure Dart, no native code**, so it builds on Windows too. Any package used must allow commercial use, and its licence is recorded in the plan.

## 5. Edge cases

| Case | Expected |
|---|---|
| File saved by Word (has Word's last page layout) | Pages follow Word's layout, and explicit breaks still apply. |
| Exported from Google Docs or LibreOffice (no Word layout) | Pages are estimated. Explicit breaks still apply. |
| One very long paragraph spanning several pages | Split into several blocks at sentence ends, each on its own page, all but the last with `continues: true`. |
| A table longer than a page | Rows flow onto the next page. Estimated: no row splits. With Word's layout, a row Word split is split at the same place. |
| Landscape section in the middle of a portrait document | The estimate uses each section's own page size and margins. |
| Two- or three-column section | Text is read in order, column by column (document order already is). The estimate allows for the narrower columns. |
| Tracked changes not yet accepted | Read as if accepted (4.1). |
| Hidden text | Dropped. |
| Mixed English and Hindi | Both are extracted. The language is the dominant one, or `unknown`. |
| Images only (for example scanned pages pasted into Word) | Completes, with every page `hasText: false`, and flags `likelyScanned`. |
| Empty document | One page, `hasText: false`. |
| Password-protected DOCX | `docx.encrypted`. |
| An old `.doc` file renamed to `.docx` | `docx.unsupported`. |
| Not a DOCX (bad ZIP, or `word/document.xml` missing) | `docx.corrupted`. |

## 6. Quality corpus and acceptance thresholds

**Corpus:** at least **12 real DOCX files**, plus generated test files for the edge cases. Same source rule as ST-02 Q2: openly licensed files in the repo, and your own files tested locally from a git-ignored folder.

| Kind | At least |
|---|---|
| Saved by Word, with Word's last page layout | 5, including 2 of 50 pages or more |
| Exported from Google Docs | 2 |
| Saved by LibreOffice | 2 |
| With tables | 3 |
| With numbered and bulleted lists | 3 |
| With heading styles at 2 or more levels | 4 |
| With tracked changes or text boxes | 1 each |
| In Hindi or another Indic script | 1 (reported only, as in ST-02) |

**Ground truth:** for each file, 3 sample passages, each with the expected text in order and, where it can be known, the expected page.

- **Expected pages, decided 2026-12-01.** Without Word on the development machine, the only record of Word's pages is in the file, and it is unreliable: Word leaves out page marks (`w:lastRenderedPageBreak`), even in plain text; it records none inside a table of contents; and a contents section's printed page numbers can disagree with the marks. So:
  - **Gated now:** the page total with Word's layout, against the page count Word saved in `docProps/app.xml` (reliable when plausible).
  - **Added when available:** passage pages checked by hand in Word for the web, which lays pages out like desktop Word. Only those checked pages are gated at 100%.
  - Drafted expected pages from the file's own record are reported, not gated.
- **LibreOffice's rendering** checks the passages' text and order, and is a sanity check on pages. It never defines the expected page, because its layout differs from Word's.

**Thresholds:**

| Measure | Threshold |
|---|---|
| Text completeness against ground truth | ≥ 99% |
| Reading order correct on sample passages | 100% |
| Headings with a heading style marked `heading`, with the right level | 100% |
| Explicit page breaks respected | 100% |
| **Word's layout, total:** page count within 2% of Word's saved page count, on files where that count is plausible (at most about 1,000 words a page) | All such files, misses listed |
| **Word's layout, passages:** sample passage on the page Word for the web shows (checked by hand) | 100% of checked passages; drafted pages reported only |
| **Estimated pages** (the same Word-saved files, with Word's layout ignored): sample passage within ±1 page of Word's page | ≥ 80% |
| Estimated total page count within 10% of Word's | ≥ 80% of files |
| Output passes ST-01 validation | 100% of files |
| Performance budgets (4.6) | Met on the reference phone |

The estimate is tested against Word's own layout by running the same files twice: once using Word's layout, and once ignoring it.

**Decided 2026-12-02 (H3): misses accepted, with one fix.** Word for the web turned out not to lay pages out like desktop Word: on 4 of 7 files its page total differs from desktop Word's saved count (by up to 31%). So passage pages, checked there, are **reported, not gated**. The other misses are accepted too (listed in `spec6-comparison.md`). DOCX pages stay approximate; text and order are gated as before. The fix: when Word's layout marks give a page total more than 10% (and more than 1 page) away from Word's saved count, the file is estimated instead (plan 4.4).

## 7. Errors

| Error | When |
|---|---|
| `docx.encrypted` | The file is password-protected. Word stores these in a different container, not a normal ZIP. |
| `docx.corrupted` | Not a valid ZIP, the main document part is missing, or its XML can't be read. |
| `docx.unsupported` | A real Word file in a format ST-03 doesn't read: binary `.doc`, or Strict Open XML. |
| `docx.tooLarge` | Over the size limit (50 MB, PRD 8.2), or the text parts expand past the zip-bomb limit (4.6). |
| `extract.cancelled` | The caller cancelled. |

Flag, not an error: `likelyScanned` is set when the document contains images but no text.

## 8. Acceptance criteria

1. A DOCX extractor implements the ST-02 `Extractor` interface unchanged, and runs in `IsolateExtractor`.
2. Its maps pass ST-01 validation for every file in the corpus, with `pageKind: approximate`.
3. Paragraphs, list items and table rows come out in document order, and every heading-styled paragraph is a `heading` block with its level kept.
4. Every explicit page break starts a new page, and a block after the Nth explicit break is never on a page before N + 1.
5. On a file with Word's last page layout, a passage from Word's page 12 has `page: 12`.
6. A paragraph that crosses a page boundary is split at a sentence end, and the first part has `continues: true`.
7. Tables are read row by row, as in section 4.4, and merged cells are read once.
8. The corpus exists with ground truth, and the thresholds in section 6 are met, or the misses are recorded and a decision is taken.
9. The performance budgets in 4.6 are met on the OnePlus Nord 5G with a release build, and recorded for the Pixel 10a.
10. Cancel within 1 s, progress reported, no network calls, and pure Dart with no native code.
11. Each error in section 7 is produced by at least one test.

## 9. Open questions

| # | Question | Answer |
|---|---|---|
| Q1 | Should tables be read row by row, or skipped with a note? (Story acceptance criteria, ST-01 Q2.) | **Decided:** **Read row by row** (4.4). Tables in proposals and reports often hold content that matters, and the map already supports `tableRow`. ST-06 or a later setting can let users skip them. |
| Q2 | Should footnotes and endnotes be read? Where? | **Decided:** **Not in ST-03.** Read in place, they interrupt the sentence. Read at the end of the page, they break the "one passage, one page" rule. Count them in the report. Decide in ST-06 alongside the reference role. |
| Q3 | Should list numbers be spoken ("3. Install the app")? Word computes them and they aren't stored as text. | **Decided:** **Yes, for numbered lists:** include the number as Word would display it (1., a), i.), so steps keep their meaning. Bullets are dropped. Unusual number formats fall back to no number. |
| Q4 | Should heading blocks be marked `heading` here, when ST-02 left that to ST-05? | **Decided:** **Yes.** Unlike in a PDF, Word headings come from explicit styles and are exact. ST-05 still builds the section list. |
| Q5 | Should Word's last page layout be used, given it reflects the author's computer and may be out of date? | **Decided:** **Yes.** It is the closest available match to what the user sees in Word. Where it is missing, pages are estimated. The UI calls all DOCX pages approximate either way. |
| Q6 | What about a file that is mostly a pasted PDF or scanned images? | **Decided:** Treated like a scanned PDF: `likelyScanned`, and ST-07 explains it. No OCR (future phase). |
