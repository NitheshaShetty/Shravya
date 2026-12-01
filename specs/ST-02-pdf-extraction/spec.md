# ST-02 · PDF extraction with page map: Spec

| | |
|---|---|
| **Story** | [ST-02](../../docs/story.md#st-02--pdf-extraction-with-page-map) |
| **PRD** | 8.2, 8.3, 8.7.1 (Page definition by file type), 10, 11 (Performance) |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md), Done: the document map, position and scope contract |
| **Decision it tests** | [ADR 0001](../../docs/decisions/0001-on-device-extraction.md): extraction runs on the device |
| **Status** | Done, 2026-12-01. See [verification](verification.md) |
| **Next** | [plan.md](plan.md) |

## 1. Why

PDF is the most common format users will bring (PRD 8.2, Must have), and the hardest one to extract well. "Start from page 42" only works if every piece of text knows which page it came from.

This story also tests ADR 0001. If on-device extraction can't read real PDFs well enough, we need to find out now, before the app is built on top of it.

## 2. Scope

**In scope**
1. Turn a text-based PDF into an ST-01 document map: a manifest and text chunks.
2. Real PDF page numbers, plus the printed page labels where the PDF defines them.
3. Group text into blocks (paragraphs) in reading order, each on exactly one page.
4. Split paragraphs that cross a page boundary, using the `continues` flag.
5. Mark pages with no extractable text (`hasText: false`).
6. Document-level fields: fingerprint, title, language, totals.
7. Stream page by page: bounded memory, cancellable, with progress, and the first pages usable early.
8. A shared **`Extractor` interface** that DOCX (ST-03) and TXT (ST-04) extraction will also use.
9. A **quality corpus** of real PDFs, with measured results: the go or no-go check for ADR 0001.

**Out of scope** (each belongs to a later story that improves the same map)

| Not here | Where | What ST-02 produces instead |
|---|---|---|
| Sections and chapters | ST-05 | `hasSections: false`, no sections. Font size and weight are kept internally, so ST-05 can detect headings. |
| Header, footer and page-number roles | ST-06 | Every block has `role: body`. |
| Joining hyphenated line breaks | ST-06 | The text is kept exactly as the PDF has it. |
| Explaining corrupted, encrypted, empty and scanned files to the user | ST-07 | A typed error or flag only (section 7). |
| OCR of scanned pages | Future phase | `hasText: false`. |
| Storing maps on the phone, the library | ST-09, ST-18 | The output goes to a sink interface (section 4.7). |

## 3. Terms

| Term | Meaning |
|---|---|
| **Text-based PDF** | A PDF whose pages contain real text objects, not just pictures of text. |
| **Page label** | The printed number a PDF can define for a page (for example `iv`, or `4`), separate from its position in the file. |
| **Reading order** | The order a person would read a page in: top to bottom, and column by column for multi-column layouts. |
| **Corpus** | The set of real PDFs used to measure extraction quality (section 6). |

## 4. Requirements

### 4.1 Pages

- Every page in the PDF produces one page entry, numbered 1 to N in file order. Page numbers must match what a PDF viewer shows (PRD 8.7.1).
- **Page labels:** when the PDF defines page labels, each page's `label` is set from them, for example roman numerals for a preface, or starting at 1 after a cover. Otherwise `label` is null.
- A page with no extractable text gets `hasText: false` and no blocks. It still appears in the page list, so later page numbers stay aligned.
- The manifest's `pageKind` is `pdf`.

### 4.2 Blocks and reading order

- Text on a page is grouped into blocks, roughly one per paragraph, list item or caption. A heading-like line is also its own block.
- Block `kind` is `paragraph` or `listItem` in ST-02. Bullets and numbered items are detected as `listItem`. ST-05 may later change `kind` to `heading`.
- **Single-column pages** are read top to bottom.
- **Multi-column pages** (2 or 3 columns, as in papers and newsletters): each column is read in full before the next, left to right.
- Text that isn't part of the main flow (a sidebar, a footnote, a figure label) may come out in a different order. Wherever it ends up, no text is dropped.
- **Tables** are read row by row, left to right. Each row becomes one block. Proper `tableRow` handling is shared with ST-03 (ST-01 spec Q2).
- Text inside the PDF that the user can't see is not extracted: hidden text, text outside the page area, and white-on-white text.
- Rotated pages (90°, 180°, 270°) are read in the orientation the viewer displays.

### 4.3 Text normalisation

- Unicode is normalised to NFC.
- Typographic ligatures are expanded, for example "ﬁ" to "fi".
- Runs of whitespace collapse to one space, and blocks are trimmed. Line breaks inside a paragraph become spaces.
- Characters with no Unicode mapping (common in poorly built PDFs) are dropped, and counted. The count is reported per document (section 6) so bad PDFs can be identified.

### 4.4 Paragraphs across pages

- When a paragraph runs from the bottom of one page onto the next, it becomes two blocks, one on each page. The first gets `continues: true` (ST-01 spec 4.3).
- Detection rule: the last block on a page doesn't end with sentence-ending punctuation, **and** the first block on the next page starts with a lower-case letter or continues the sentence. False negatives are acceptable, and simply produce a short pause in speech. False positives must be rare (section 6).

### 4.5 Document-level fields

| Field | Rule |
|---|---|
| Fingerprint | SHA-256 of the file's bytes, computed while streaming (ST-01 plan 3.2). |
| Title | The PDF's metadata title, if it is present and meaningful (not "Untitled" or "Microsoft Word - …"). Otherwise the file name without its extension. ST-05 may improve this later from the first heading. |
| Language | Detected from the text when the result is confident. Otherwise `unknown`. Uses BCP 47 tags (`en`, `hi`, …). |
| Totals | Page count and word count. Sections are 0 in ST-02. |
| Extractor | The extractor's name and version, so maps can be regenerated when the extractor improves. |
| Chunk size | `chunkPages` = 20 (ST-01 plan 3.1). |

### 4.6 Performance and resources

Measured on a **reference mid-range Android phone** (definition below) with a release build.

| Measure | Budget |
|---|---|
| First 20 pages extracted (enough to start listening) | ≤ 2 s |
| 120-page text PDF, whole document | ≤ 15 s |
| Peak extra memory during extraction, any size up to 1,000 pages | ≤ 150 MB |
| Blocking the UI | Never. Extraction runs off the main thread, and the app stays responsive. |
| Cancel | Stops within 1 s and leaves no partial map behind. |
| Progress | Reported per page, so the UI can show "Preparing document: page 37 of 120". |

**Test phones:**

| Phone | Role |
|---|---|
| **OnePlus Nord 5G** (2020, Snapdragon 765G) | **Reference phone.** The budgets must be met on it. It is older than a typical 2022 mid-range phone, so passing here leaves headroom for most users. |
| **Pixel 10a** (2026) | Second device: confirms results on a current phone and a recent Android version. |
| iPhone | None available yet. On iOS, ST-02 checks that extraction works correctly, using the simulator. The iOS performance budgets are measured once a real iPhone is available, and are recorded as pending until then. |

### 4.7 Streaming output and the `Extractor` interface

- Extraction produces its output **chunk by chunk** (20 pages at a time) to a sink provided by the caller, followed by the manifest when it finishes. Nothing requires the whole document in memory.
- The first chunk is available as soon as its pages are done. This lets PRD 8.7.1 ("Playback should begin from the chosen point as soon as that portion is ready") work later.
- The same interface serves ST-03 and ST-04. It has inputs (a file and options), outputs (chunks, the manifest, progress) and typed errors (section 7).
- The finished output **must pass ST-01 validation**, both structural and semantic, with no errors. A test checks this for every corpus document.

### 4.8 Privacy and dependencies

- Extraction makes **no network calls** (ADR 0001).
- Any PDF library used must be usable in a commercial app, on both Android and iOS, without per-user fees. Its licence is recorded in the plan.

## 5. Edge cases

| Case | Expected |
|---|---|
| Cover page that is only an image | Page 1 has `hasText: false`. The rest are extracted normally. |
| PDF with page labels that restart (i, ii, iii, then 1, 2, 3) | Labels follow the PDF, and page numbers stay 1 to N. |
| Page labels defined with a prefix (`A-1`) | The label is the full string `A-1`. |
| A page that is one large table | One block per row, in row order. |
| Text drawn character by character (common in some generators) | Characters are joined into words and lines correctly, with no "w o r d s". |
| Very long page (a poster, or a single-page export of a web article) | Extracted fully. Still one page, possibly many blocks. |
| Duplicate text drawn twice (some generators fake bold this way) | It comes out once. |
| Mixed scripts on one page (English and Devanagari) | Both are extracted. The language is the dominant one, or `unknown`. |
| Password-protected or corrupted file | Stops with a typed error (section 7). No partial map. |
| Every page has no text (a scanned PDF) | The extraction completes, with every page `hasText: false`, and flags `likelyScanned`. ST-07 shows the message. |

## 6. Quality corpus and acceptance thresholds

This section is the go or no-go check for ADR 0001.

**Corpus:** at least **20 real PDFs**, covering:

| Category | At least |
|---|---|
| Business reports and specs (single column, headers and footers) | 4 |
| Academic papers (2 columns, footnotes) | 3 |
| Manuals and documentation (lists, tables) | 3 |
| Books or long documents (100 pages or more, page labels) | 3 |
| Slides exported to PDF | 2 |
| Generated by Word, Google Docs, LaTeX, browsers' "Print to PDF" | Spread across the above |
| Documents in Hindi or another Indic script | 2 (see Q1) |
| Scanned (image-only) | 1 |

**Ground truth:** for each document, 3 hand-checked sample pages: the expected text, in order, per page.

**Thresholds** (Latin-script documents):

| Measure | Threshold |
|---|---|
| Every block on the correct page | 100% |
| Page labels match the PDF viewer, where defined | 100% |
| Text completeness: characters of the ground truth present in the extracted text for that page | ≥ 98% |
| Reading order correct on single-column sample pages | ≥ 95% of pages |
| Reading order correct on multi-column sample pages | ≥ 80% of pages, with failures listed |
| False `continues: true` | ≤ 1 per 100 pages |
| Output passes ST-01 validation | 100% of documents |
| Performance budgets (4.6) | Met on the reference phone |

**Report:** a results table per document is stored with the corpus: pass or fail per measure, timings, and unmapped-character counts.

**If thresholds aren't met:** record which ones, and revisit ADR 0001 (for example, an opt-in server extractor for difficult files) before continuing to ST-03.

## 7. Errors

Errors are typed, so ST-07 can turn them into clear messages. ST-02 defines and returns them, but doesn't write the user-facing wording.

| Error | When |
|---|---|
| `pdf.encrypted` | The PDF needs a password to open. |
| `pdf.corrupted` | The file can't be parsed as a PDF. |
| `pdf.unsupported` | Valid, but uses a feature the extractor can't handle (for example, XFA forms only). |
| `pdf.tooLarge` | Over the configured limit for page count or file size (default 50 MB, PRD 8.2). |
| `extract.cancelled` | The caller cancelled. |

A flag, not an error: `likelyScanned` is set when at least 80% of pages have no text. The extraction still finishes.

## 8. Acceptance criteria

1. An `Extractor` interface exists, with typed errors and progress, that ST-03 and ST-04 can implement unchanged.
2. A PDF extractor implements it and produces a map that passes ST-01 validation for every text-based document in the corpus.
3. Given a 120-page PDF, page numbers 1 to 120 match the PDF viewer, and a block from page 42 has `page: 42` (PRD 8.7.1 acceptance criterion).
4. Given a PDF with page labels (cover, roman-numeral preface, then arabic numbers), every page's `label` matches what the PDF viewer shows.
5. Given an image-only page, it appears with `hasText: false` and no blocks.
6. Given a paragraph that runs across a page break, it is split into two blocks, and the first has `continues: true`.
7. The corpus exists with ground truth, and the thresholds in section 6 are met, or the misses are recorded and ADR 0001 is revisited.
8. The performance budgets in section 4.6 are met on the OnePlus Nord 5G, measured with a release build, and recorded for the Pixel 10a. iOS correctness is checked on the simulator, and iOS performance is recorded as pending until a real iPhone is available.
9. Extraction never blocks the UI, can be cancelled within 1 s, reports progress per page, and makes no network calls.
10. Each error in section 7 is produced by at least one test file.

## 9. Open questions

| # | Question | Proposed answer |
|---|---|---|
| Q1 | Must Hindi or other Indic-script PDFs meet the thresholds in ST-02? Extracting Devanagari from PDFs is often unreliable, because characters can come out in the wrong order. This depends on PRD Open Question 7 (launch languages). | **Measure and report them, but don't block ST-02 on them.** Treat them as a known risk until launch languages are decided. If Hindi is a launch language, raise a dedicated story. |
| Q2 | Where do the corpus PDFs come from? These are our test files, not users' uploads, and copyrighted PDFs can't be committed to the repo. | **Decided:** public-domain and openly licensed PDFs in the repo (for example government reports, arXiv papers with CC licences, and open manuals). Your own real-world PDFs are tested locally from a git-ignored folder, with only the results committed. |
| Q3 | Which phone is the reference device? | **Decided:** OnePlus Nord 5G is the reference phone, with the Pixel 10a as the second device (section 4.6). iOS performance is pending until a real iPhone is available. |
| Q4 | Should ST-02 also flag obvious headers and footers, since the positions are already known? | No. Keep ST-02 focused on text and pages. ST-06 does it properly, across pages. |
