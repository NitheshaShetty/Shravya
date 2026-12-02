# ST-03 · DOCX extraction with approximate pages: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-01 |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |
| **Next** | [tasks.md](tasks.md) |

## 1. Approach in one paragraph

A DOCX file is a ZIP of XML files. We open the ZIP from the file without loading it into memory, read only the text parts, and walk `word/document.xml` as a **stream of XML events**, building blocks in document order. Styles and list numbering (`styles.xml`, `numbering.xml`) are read first, because each paragraph needs them. Each block goes to a **paginator**. It closes a page at every explicit break and at every one of Word's last rendered breaks (when the file has them). Otherwise it closes pages by an **estimate of how much vertical space each block takes**, using the page size, margins, font sizes and spacing in the file. Pages go into chunks and to the sink exactly as in ST-02. The code is pure Dart. Before this, ST-02's shared code (the interface, isolate runner, text helpers and corpus scoring) moves into a small **core package**, so the DOCX package has no PDFium dependency, and its tests run on Windows as well as in CI.

## 2. Library choice

| Option | Gives | Licence | Verdict |
|---|---|---|---|
| **`archive` 4.7 + `xml` 7.1** | ZIP reading from a file stream; one entry decompressed at a time. XML as a stream of events (`toXmlEvents`) | MIT, MIT | **Chosen** |
| `docx_to_text` and similar | Plain text only. No styles, lists, tables or page breaks | Mixed | Rejected: too little structure |
| `docx_template` | Writing DOCX, not reading | MIT | Not relevant |
| Platform converters (Android, iOS) | No DOCX text API on either platform | | Not available |

**Checked on 2026-12-01, in a scratch project:** both resolve with Dart 3.14. A test DOCX with a 4 MB `document.xml` (60,000 paragraphs) and a 20 MB image opened, decompressed only `document.xml`, and parsed in 0.7 s on this PC. The image was never read.

## 3. Package layout

**Step 1: split ST-02's shared code into a core package.** This is a move with no behaviour change. `shravya_extract` re-exports everything, so its public API, its tests and the bench app stay the same.

```
packages/shravya_extract_core/          pure Dart; depends on shravya_contracts, crypto, unorm_dart
  lib/shravya_extract_core.dart          Extractor interface, errors, cancel, isolate runner, fingerprint, text helpers
  lib/corpus.dart                        scoring (moved from shravya_extract/tool/scoring.dart), shared by both corpus reports
  lib/src/
    extractor.dart, cancel.dart, isolate_runner.dart, fingerprint.dart   (moved, unchanged)
    text/normalize.dart, text/language.dart                              (moved, unchanged)
    chunking.dart                        page-to-chunk assembly and manifest totals, taken out of pdf_extractor's _Run so both extractors share it
    corpus/scoring.dart

packages/shravya_extract/               PDF (ST-02), now depends on shravya_extract_core and re-exports it

packages/shravya_extract_docx/          NEW, pure Dart; depends on shravya_extract_core, archive, xml
  lib/shravya_extract_docx.dart
  lib/src/
    docx_extractor.dart                  orchestration: open, read parts, walk the body, paginate, chunk, manifest, errors
    package_reader.dart                  container checks (ZIP vs encrypted vs .doc), parts list, zip-bomb limit
    styles.dart                          styles.xml: style inheritance, heading levels, fonts, spacing; docDefaults
    numbering.dart                       numbering.xml: list levels and formats, counters, "3." / "a)" / "iv." text (Q3)
    body_reader.dart                     document.xml event walk: paragraphs, runs, tables, text boxes, breaks, tracked changes, fields
    blocks.dart                          paragraph and table-row text to ST-01 blocks; kinds; heading levels kept aside
    paginator.dart                       page boundaries: explicit, Word's rendered, estimated (4.4)
    layout_model.dart                    vertical space per block: lines x line height + spacing
    section_props.dart                   sectPr: page size, margins, columns, orientation, break type
  test/
  tool/corpus_report.dart                DOCX quality report (spec 6), using lib/corpus.dart from core

corpus/docx/                             committed open-licence DOCX files
  SOURCES.md
  ground-truth/<file>.json
corpus/results/docx-report.md            generated
corpus/local/                            your own files (PDF or DOCX), git-ignored, as before

tools/extract_bench/                     also bundles DOCX files and runs the DOCX extractor
```

## 4. Key design

### 4.1 Opening the file (spec 4.6, 7)

1. Check the file size before anything else (`docx.tooLarge` over 50 MB).
2. Read the first 8 bytes:
   - `PK\x03\x04`: a ZIP. Carry on.
   - `D0 CF 11 E0`: an OLE container. Look in its directory for a stream named `EncryptedPackage` (a password-protected DOCX gives `docx.encrypted`) or `WordDocument` (an old `.doc` gives `docx.unsupported`). Otherwise `docx.corrupted`.
   - Anything else: `docx.corrupted`.
3. Open the ZIP with `InputFileStream`. Find the main document through `[Content_Types].xml` (normally `word/document.xml`). If it's missing, `docx.corrupted`. Strict Open XML (a different namespace) gives `docx.unsupported`.
4. **Zip-bomb limit:** the total expanded size of the parts we read is capped at 256 MB, and no part may expand more than 100 times its compressed size. Over either gives `docx.tooLarge`. Media parts are never decompressed.
5. Fingerprint the file bytes with the shared streaming SHA-256.

### 4.2 Styles and numbering

- `styles.xml` is read into a small map: style ID to its parent (`basedOn`), outline level, font size, bold, spacing before and after, line spacing, "keep with next" and "page break before". The values are resolved through the inheritance chain once and cached. `docDefaults` give the base font size and spacing.
- **Headings (Q4):** a paragraph is a `heading` if its style, or the paragraph itself, has an outline level 0 to 8 (Heading 1 to 9), or its style is `Title` (level 0, kept as "title"). Built-in heading style IDs are matched by `w:name` ("heading 1"), not the ID, because the IDs are translated in non-English Word.
- **Numbering (Q3):** `numbering.xml` gives, for each list and level, the format (`decimal`, `lowerLetter`, `upperLetter`, `lowerRoman`, `upperRoman`, `bullet`, …) and the level text (for example `%1.%2.`). Counters run in document order and are kept per abstract list: as in Word, list IDs that share an abstract list continue one count, unless a list ID restarts it with `w:lvlOverride/w:startOverride` (corrected during C2). Start values come from `w:start`. The text is prefixed to the item ("3. Install the app"). Bullets and unknown formats add nothing.

### 4.3 Walking the body (spec 4.1, 4.2)

A single forward pass over the XML events, with a small state machine. Nothing from `document.xml` is kept after its block is sent on.

| XML | What happens |
|---|---|
| `w:p` | Starts a paragraph. Its properties (`w:pPr`: style, numbering, outline level, page break before, section break) apply to it. |
| `w:r/w:t`, `w:tab`, `w:br` (line), `w:noBreakHyphen`, `w:sym` | Text, a space, a space, "-", the symbol's character where it maps to Unicode. |
| `w:br w:type="page"` | An explicit page break at this point in the paragraph. |
| `w:lastRenderedPageBreak` | Word's rendered break at this point (used per 4.4). |
| `w:sectPr` inside `w:pPr` | A section ends after this paragraph. Its break type (`nextPage`, `oddPage`, `evenPage`, `continuous`, `nextColumn`) and page settings apply to the section before it. The body's last `w:sectPr` covers the final section. The paginator is told when each section ends. |
| `w:del`, `w:moveFrom` | Skipped (changes treated as accepted). |
| `w:ins`, `w:moveTo` | Read as normal text. |
| `w:vanish` in run properties | That run is skipped (hidden text). |
| `w:fldChar` begin/separate/end, `w:instrText` | Text between "separate" and "end" (the displayed result) is kept, and the field code is dropped. `w:fldSimple` keeps its displayed runs. |
| `w:hyperlink`, `w:smartTag`, `w:sdt` (content controls) | Their text is read in place. |
| `w:tbl`, `w:tr`, `w:tc` | Table handling (4.5). |
| `w:txbxContent` (inside `w:drawing` or `mc:AlternateContent` / `w:pict`) | Collected while inside the anchoring paragraph, and sent as their own blocks after it. Only the `mc:Choice` branch is read, so a text box isn't read twice. |
| `w:footnoteReference`, `w:endnoteReference`, `w:commentReference` | Counted for the report. No text (Q2). |
| `m:oMath` | Skipped, and counted. |
| `w:drawing` without a text box, `w:pict`, `w:object` | An image: counted, so `likelyScanned` can be set (spec Q6). |

Paragraph text goes through the shared `normalizeBlockText` (NFC, ligatures, whitespace). An empty result produces no block.

### 4.4 Pagination (spec 4.3, Q5)

The paginator receives blocks in order, plus break events, and decides on which page each block sits.

**Modes,** chosen once per document:
- **Rendered:** the file has at least one `w:lastRenderedPageBreak`, and its rendered breaks are consistent (no more breaks than about 1 per 40 words, to guard against odd producers). Word's breaks plus explicit breaks decide every page. No estimate.
- **Estimated:** otherwise. Explicit breaks plus the space model below.
- **Check against Word's count (added 2026-12-02, H3):** before choosing Rendered, the file is laid out once from Word's marks with nothing sent. If that total is more than 10% and more than 1 page away from Word's saved page count, the file is Estimated. Done only when Word saved 300 pages or fewer (`wordLayoutCheckMaxPages`), because it reads the file twice and longer files would push the first chunk past 2 s. Found on the MMR file: its marks gave 28 pages, Word saved 20, and Word for the web shows 20.

The extractor takes a `paginationMode` setting in its constructor (`auto`, `estimateOnly`), not in `ExtractionOptions`, so the shared interface stays unchanged. The corpus report runs each Word-saved file twice: `auto` and `estimateOnly` (spec 6).

**A break in the middle of a paragraph** (a rendered break, or an explicit `w:br` page break) splits the paragraph there. The first part gets `continues: true` unless the split falls exactly after sentence-ending punctuation.

**Explicit breaks.** `w:br type=page`, `pageBreakBefore`, and section breaks of type `nextPage`, `oddPage` or `evenPage` always start a new page. No blank filler page is added for odd or even (spec 4.3). Two breaks in a row with nothing between them make one empty page, with `hasText: false`.

**The space model** (estimated mode). For each block:

```
usable width  = (page width - left margin - right margin - gutter) / column count
usable height = page height - top margin - bottom margin - header/footer allowance
chars per line = usable width / (average char width x font size)
lines         = sum over wrapped lines of ceil(text length / chars per line), at least 1
block height  = lines x line height + space before + space after
line height   = font size x line spacing (w:spacing w:line, auto = 1.15 x font size x the multiple)
```

- **Average character width** starts at 0.5 x the font size for Latin text, and 0.6 for Devanagari. It is tuned on the Word-saved corpus files (task group H), never on a single file.
- **Table rows:** the height of the tallest cell, using each cell's width from `w:tcW` / `w:gridCol`.
- **Headings** use "keep with next": a heading that would end a page moves to the next one.
- **Multiple columns** (`w:cols`): the usable height is multiplied by the column count, using the narrower width.
- **When a block doesn't fit:**
  - If the remaining space is under 15% of the page, or the block is a heading or table row, the whole block moves to the next page.
  - Otherwise the paragraph is split at the last sentence end that fits, and the first part gets `continues: true`. Sentence ends: `.`, `!`, `?`, `।` followed by a space, ignoring common abbreviations ("e.g.", "Dr.", "No.").
  - A paragraph with no sentence end that fits moves whole. A paragraph longer than a whole page is split at sentence ends across as many pages as needed, or at the last word boundary if a single sentence is longer than a page.

### 4.5 Tables (spec 4.4, Q1)

- Each `w:tr` becomes one `tableRow` block. Each cell's paragraphs are joined with spaces, and the cells with ", ". Empty cells are skipped.
- `w:gridSpan` cells count once. `w:vMerge` continuation cells (no `w:val="restart"`) are empty and skipped.
- A nested `w:tbl` inside a cell is flattened into that cell's text, row by row.
- **Layout tables** (exactly one row or one column) are emitted as ordinary paragraphs, one per cell paragraph, with their own kinds (a heading inside stays a heading).
- In estimate mode a row never splits across pages (4.4). With Word's layout, a row Word split over pages is split at Word's marks: each cell's text is cut at its marks, and part j of every cell makes the row's block on page j. Word marks a boundary in each cell (mid-text in one, at the start of the next cell's paragraph), so marks are judged against the whole row (decided 2026-12-01, spec 4.4).

### 4.6 Chunks and manifest (spec 4.5)

- The shared `chunking.dart` (taken out of ST-02's `_Run`) assembles pages into 20-page chunks and sends each chunk when the page after it has started, so `continues` on its last page is known. Both extractors use it, so they behave the same.
- Block IDs: `p<page>-b<n>`, as in ST-02.
- **Title:** `docProps/core.xml` `dc:title` if meaningful (ST-02's `pickTitle` rules), else the first `Title`-styled paragraph, else the file name.
- **Language:** shared `detectLanguage` on the first 5,000 letters. If the result is `unknown` and over 80% of runs share one `w:lang` (en or hi), use that.
- **Extractor:** name `shravya-docx`, version starting at 0.1.0. Bumped whenever the output changes.
- **Report:** `ExtractionReport` as today (`unmappedChars` 0, `pagesWithoutText`, `likelyScanned`). A `DocxExtractionResult` adds the heading levels per block ID (for ST-05), and counts of footnotes, endnotes, comments, equations and images, plus the pagination mode used.
- `likelyScanned`: the document has images and fewer than 20 words of text in total.

### 4.7 Isolate and streaming

- Runs in the shared `IsolateExtractor`, unchanged.
- Chunks are sent while the body is still being read. The first chunk is ready once page 21 has started.
- `cancel.checkpoint()` every 200 XML events, and between parts.
- **Progress:** DOCX has no page count until the end. `ExtractionProgress(page, pageCount)` reports the current page, with `pageCount` as the running estimate from the document's word count in `docProps/app.xml` (when present, else the current page), and the true count at the end. The interface stays unchanged. Only the meaning of `pageCount` for DOCX ("estimate until done") is documented.

## 5. Test and measurement plan, mapped to the spec's acceptance criteria

Test fixtures are **generated in the tests** by a small DOCX writer (`test/support/docx_builder.dart`). It writes minimal valid DOCX XML for each case: styles, lists, tables, breaks, sections, text boxes, tracked changes, fields and hidden text. Real files from Word, Google Docs and LibreOffice come from the corpus.

| Spec acceptance criterion | How it is checked |
|---|---|
| 1. Implements the interface, runs in the isolate | The ST-02 isolate tests run again with the DOCX extractor. |
| 2. Validation, `approximate` | Every fixture and corpus file is run with `validateOutput: true`. |
| 3. Order, headings with levels | Fixtures: mixed paragraphs, lists, a table, headings 1 to 3 and Title. A heading style with a translated ID ("Überschrift1" named "heading 1"). |
| 4. Explicit breaks | Fixtures: `w:br` page breaks, `pageBreakBefore`, and nextPage, oddPage and continuous section breaks. A block after the Nth break is on page N + 1 or later. |
| 5. Word's page 12 | A fixture with rendered breaks: the passage after the 11th break is on page 12. Corpus: every sample passage is on Word's page. |
| 6. Split at a sentence end | Estimated mode with a long paragraph: the split falls after ". ", and the first part has `continues: true`. A mid-paragraph rendered break splits there. |
| 7. Tables | Fixtures: header and data rows, gridSpan, vMerge, a nested table, a one-column layout table. |
| 8. Corpus thresholds | `tool/corpus_report.dart` writes `corpus/results/docx-report.md`, in CI and locally. |
| 9. Performance | The bench app on the Nord and Pixel. A generated 120-page DOCX (about 60,000 words) is committed as a fixture, plus corpus files. |
| 10. Cancel, progress, no network, pure Dart | Isolate cancel test on the 120-page fixture. The no-network CI step covers the new package. The CI job runs the package's tests on Windows too, which also proves that no native code is involved. |
| 11. Every error | Fixtures: a password-protected DOCX (made once with LibreOffice and committed), an OLE file with a `WordDocument` stream (.doc), a truncated ZIP, a ZIP without `document.xml`, a Strict Open XML file, a generated zip bomb, a file over the size limit, and cancel. |

**Unit tests** cover styles inheritance, numbering text (decimal, letters, roman, multi-level `%1.%2.`, restarts), the space model (lines for a given width and font size), and the sentence splitter.

**Scoring** (spec 6) reuses ST-02's scoring for text completeness and order, and adds:
- **Page match:** for each sample passage, its page in the output against the expected page.
- **Page distance:** in `estimateOnly` mode, the difference from Word's page for each sample passage (the share within ±1), and the total page count against Word's.

## 6. Corpus

- **Sources:** UK government publications on GOV.UK (many are Word files under the Open Government Licence, which allows commercial reuse), US federal agency templates and guides (public domain), and open-source project documentation in DOCX form. `SOURCES.md` records each file's URL, licence, producer (Word, Google Docs or LibreOffice, read from `docProps/app.xml`) and category.
- **Google Docs exports:** openly licensed text (for example a public-domain article), pasted into Google Docs and downloaded as DOCX. This needs your Google account (a task for you).
- **LibreOffice:** openly licensed ODT files saved as DOCX with LibreOffice, in CI or locally.
- **Ground truth:**
  - Text is drafted with `pandoc` in CI, which reads DOCX independently of our code. The draft is then checked by hand against the file opened in Word or LibreOffice, 3 passages per file.
  - Expected pages come from Word's rendered breaks where present. For other files, the page is noted while checking the passage in a viewer (LibreOffice's layout stands in for Word's there).
- Your own DOCX files go in `corpus/local/`, as with PDFs.

## 7. Dependencies

| Package | Use | Licence |
|---|---|---|
| `archive` ^4.7.1 | ZIP reading | MIT |
| `xml` ^7.1.0 | XML event parsing | MIT |
| `shravya_extract_core` (path) | Interface, isolate runner, text helpers, chunking, scoring | Ours |
| `shravya_contracts` (path) | Models and validation | Ours |

All are permissive, with no per-user fees, pure Dart and no network.

## 8. Risks

| Risk | Mitigation |
|---|---|
| The core split breaks ST-02 | It is a move with re-exports. ST-02's tests, corpus report and macOS comparison must stay green and give identical output before any DOCX code lands (task group A). |
| Page estimates are poor without real font metrics | Spec allows ±1 page for 80% of passages. Most Word files carry Word's own breaks, which need no estimate. The model is tuned against the Word-saved corpus with those breaks hidden. |
| Word's rendered breaks are stale (the file was edited elsewhere after Word last saved it) | Accepted (spec Q5). The consistency check (4.4) falls back to the estimate when they look wrong. |
| Producers write unusual XML (Google Docs, LibreOffice, older Word) | Corpus covers all three. Unknown elements are skipped, and their text is still read when it is in `w:t`. |
| A large `document.xml` uses too much memory | Parts are decompressed one at a time and parsed as a stream. Measured on the Nord in the bench. If needed, decompress in chunks straight into the parser. |
| Text boxes appear twice (both `mc:Choice` and `mc:Fallback` hold them) | Only `mc:Choice` is read. Covered by a fixture. |
| Progress `pageCount` is only an estimate for DOCX | Documented. The UI shows "page 37" without a total for DOCX until done, a detail for ST-08. |

## 9. Out of this plan

- The section list (ST-05). Header, footer and reference roles, and footnotes (ST-06, spec Q2). User-facing messages (ST-07).
- `.doc`, `.odt`, `.rtf`. They return `docx.unsupported` or are not accepted at import (ST-08).
- TXT (ST-04), which will also use `shravya_extract_core`.
