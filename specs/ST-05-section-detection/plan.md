# ST-05 · Section detection and fallback: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-02 |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | [tasks.md](tasks.md) |

## 1. Approach in one paragraph

Each extractor already builds pages of **pending blocks** and hands them to the shared `ChunkAssembler`, which gives blocks their IDs only when it sends a chunk. A pending block can therefore still be marked as **"starts a section, with this title and level"** up to that moment. ST-05 adds that mark, and a small **section tracker** inside `ChunkAssembler`: as it sends blocks in order, it opens a section at each marked block (giving the ID, parent, start block and start page), and stamps every block with the deepest open section. Nothing sent ever changes (spec Q1). Each extractor only decides **which blocks to mark**: DOCX from heading styles, TXT from chapter lines, PDF from the outline or from heading detection. PDF detection waits for the first chunk's pages (they are pending anyway until page 21 is read) to learn the body text size, then classifies those pages and every later page as it arrives.

## 2. Library choice

Nothing new. PDF outlines are read through `pdfium_dart` (already used): `FPDFBookmark_GetFirstChild`, `GetNextSibling`, `GetTitle`, `GetDest`, `FPDFDest_GetDestPageIndex`, and `GetAction` with `FPDFAction_GetDest` for entries whose target is an action. All are in the binding (checked: `pdfium_dart` 0.4.4).

## 3. Package layout

```
packages/shravya_extract_core/
  lib/src/chunking.dart          PendingBlock gets `startsSection` (title, level); kind becomes settable
  lib/src/sections.dart          NEW: SectionTracker (IDs, parents, level rules, block stamping, manifest list)
  lib/src/text/numbering.dart    NEW: section numbering ("2.1", "Chapter IV", "Appendix A", Devanagari digits) and its depth
  lib/corpus.dart                + section scoring (match lists by title and page)

packages/shravya_extract/        PDF
  lib/src/pdf/outline.dart       NEW: read the outline (depth 1 to 3) through PDFium
  lib/src/pdf/sections.dart      NEW: outline matching (4.3) and heading detection (4.4)
  lib/src/pdf/pdf_extractor.dart marks blocks; manifest from the tracker

packages/shravya_extract_docx/   marks Heading 1 to 3 blocks (4.5)
packages/shravya_extract_txt/    marks chapter-line paragraphs (4.6)

corpus/sections/                 NEW: expected section lists, one JSON per corpus file
  pdf/<file>.json, docx/<file>.json, txt/<file>.json
  make_expected.py               drafts lists independently (qpdf outline JSON, DOCX XML, TXT regex)
(the three corpus reports gain a "Sections" part)
```

## 4. Key design

### 4.1 The mark and the tracker (spec 4.1, 4.6, Q1)

- `PendingBlock` gains `SectionStart? startsSection`, where `SectionStart(title, level)` with level 1 to 3. `kind` becomes settable, so PDF can make a block a `heading` when it marks it.
- `ChunkAssembler` owns a `SectionTracker`. In `_block` (when a block is sent, in order), the tracker:
  1. If the block is marked: applies the level rule (never more than one level below the open parent: a level-3 mark under a level-1 section becomes level 2), closes open sections at that level or deeper, opens `s<n>` with the title (cut at 120 characters on a word boundary, with "…"), parent, start block ID and page.
  2. Stamps the block's `section` with the deepest open section, or null before the first.
- At the end, the extractor builds the manifest from `run.sections`, `hasSections: sections.isNotEmpty`, and `totals.sections`.
- **Guard (spec 7):** a mark is only a mark; the tracker cannot fail. If an extractor's section logic throws, the extractor catches it, stops marking, and records `sectionsFailed` in its report. Sections already sent stay (they are valid), and later blocks stay in the last open section.

### 4.2 Numbering (shared)

`sectionNumbering(String title)` returns the depth (1 to 3, or null): "2", "2.", "2)" are 1; "2.1" is 2; "2.1.3" or deeper is 3; "Chapter 4", "Part II", "Book 3", "Appendix A", "अध्याय ४" are 1. Arabic and Devanagari digits; Roman numerals I to XL. Used by PDF levels (4.4) and TXT chapter lines (4.6).

### 4.3 PDF with a usable outline (spec 4.2, Q5, Q6)

- Read once, before page 1: a list of `(title, depth, pageIndex)` in outline order, depth 1 to 3 only. Dropped: targets outside the document, an entry whose page is before the previous kept entry's page (out of order), and duplicates (same page and title). **Usable** when at least 2 entries remain.
- Entries are grouped by target page. When a page's blocks are built, each entry for that page is matched to a block: the best match of the entry's title against the start of each block's text (normalised, case and whitespace ignored), taking the first block whose text starts with the title, or whose start is at least 80% the same (longest common prefix). Matched blocks become `heading` and are marked. Two entries never take the same block; an unmatched entry marks the first text block of the page (kind unchanged).
- An entry whose page has no text waits: it marks the first text block on the next page with text.
- The outline wins over detection (Q6): with a usable outline, no detection runs.

### 4.4 PDF heading detection (spec 4.3, Q1)

**Learning (pages 1 to 20, or all if fewer):** pages stay pending in `ChunkAssembler` until page 21 is added. Before page 21 is added (or at the end), the detector:
- computes the **document body style**: the font size and weight carrying the most characters over those pages;
- finds **running text**: block texts (normalised, digits replaced by `#`) at the top or bottom 8% of the page that occur on 3 or more of those pages;
- classifies the blocks of those pages (rules below), collects the candidate heading sizes, ranks them (largest is level 1, up to 3 ranks), and marks them.

After that, each new page is classified as it arrives, with the same body style and ranks. Running text found later: a top or bottom block whose text matches an earlier one twice more is treated as running from then on, and a block whose text equals an already-open section's title at the top or bottom of a later page is never a new section (a chapter title repeated as a running header).

**A block is a heading** (spec 4.3), when it is a paragraph or heading block (not a table row or list item), has at most 15 words and at most 2 lines, doesn't end with `.`, `,`, `:` or `;` (a bare number's dot as in "2." is allowed), and:
- its font size ≥ 1.15 × body size; or
- it is bold (weight ≥ 600) while body is not; or
- it has section numbering (4.2) and is at least body size and bold or larger.

**Never a heading:** running text; contents lines (ending in a page number, with or without dot leaders, or with 3 or more dots in a row); captions (`^(Figure|Fig\.|Table|Chart|चित्र|तालिका)\s*\d`); only digits or Roman numerals; text with no letters.

**Level:** numbering depth (4.2) when present; else the size rank; sizes between ranks take the nearer rank; larger than rank 1 is level 1; smaller than the last rank is level 3.

### 4.5 DOCX (spec 4.4)

`DocxExtractor` already knows each heading block's level (0 Title, 1 to 9). Levels 1 to 3 are marked with the block's text as the title. Title (0) and 4 to 9 are not marked. An empty heading has no block, so it is never marked. The level rule in the tracker fixes skips (Heading 1 then Heading 3).

### 4.6 TXT (spec 4.5, Q4)

At a paragraph end, a paragraph of one line with at most 8 words that matches `^(Chapter|CHAPTER|Part|PART|Book|BOOK|अध्याय)\s+([0-9०-९]+|[IVXLCivxlc]+)\b` (then optional punctuation and title) is a chapter line. The paginator's paragraph-end item carries that flag; when the block is made, it becomes `heading` and is marked level 1. A chapter line is never split over pages (it is one short line).

### 4.7 Versions and report

- Versions: `shravya-pdf` 0.8.0 to 0.9.0, `shravya-docx` 0.1.1 to 0.2.0, `shravya-txt` 0.1.0 to 0.2.0.
- Each result reports how sections were found: `outline`, `detected`, `styles` (DOCX), `chapterLines` (TXT) or `none`, plus `sectionsFailed`.

## 5. Test and measurement plan, mapped to the spec's acceptance criteria

| Spec acceptance criterion | How it is checked |
|---|---|
| 1. Sections as ST-01 4.4, validation | Core tests for the tracker (IDs, parents, level rule, block stamping, before-first-section null). Every extractor test runs with validation on. |
| 2. PDF outline | PDF fixtures made in CI with outlines (the existing fixture builder or `qpdf`), plus corpus PDFs with outlines: each entry at depth 1 to 3 is a section on its target page. |
| 3. PDF detection | Unit tests of the detector on synthetic `LayoutBlock`s: sizes, bold, numbering, running headers, contents lines, captions, page numbers. Corpus papers and slides. |
| 4. DOCX | Builder fixtures: Title, Heading 1 to 4, a skipped level, an empty heading. |
| 5. TXT | Fixtures: "CHAPTER I.", "Chapter 12 The End", "अध्याय ४", and lines that must not match ("Chapters are…", "Part of the plan"). Corpus Gutenberg books. |
| 6. Start block on its start page, heading | Checked for every section in the corpus report and by ST-01 validation (start block on start page). |
| 7. No sections | Fixtures: plain DOCX, plain TXT, a PDF of body text only. `hasSections: false`, empty list, every block `section: null`. |
| 8. Nothing changes after sending | A recording sink test: every block's `section` in each chunk equals the final map's derived section for that block. |
| 9. Corpus thresholds | Each format's existing corpus report (PDF, DOCX, TXT) gains a "Sections" part, scored by shared code in `core/lib/corpus.dart` against `corpus/sections/`. The PDF one runs in CI only (PDFium can't build on this PC). |
| 10. Performance | Bench on the Nord (release build, pre-release route), against the ST-02 to ST-04 numbers. |

## 6. Corpus

- **Expected lists**, one JSON per file in `corpus/sections/<format>/`: `{file, source: outline|hand|styles|chapters, sections: [{title, level, page}]}`.
- **Drafted independently** by `corpus/sections/make_expected.py`, then checked by hand:
  - PDF with an outline: `qpdf --json --json-key=outlines` in CI (qpdf is already installed in the `test` job), keeping depth 1 to 3 and the target page.
  - DOCX: Python reads `word/document.xml` and `styles.xml` with `zipfile` and `xml.etree`, and lists Heading 1 to 3 paragraphs.
  - TXT: Python applies the chapter-line rule to the decoded text.
  - PDF without an outline (papers, slides, the Hindi PDFs): written by hand from the extracted text and the rendered pages, level-1 headings at least.
- Files with no sections are listed with `sections: []`.

**Scoring:** an expected section is **found** when a produced section has the same level and start page, and a title that matches (normalised, at least 80% the same). Recall over expected sections, precision over produced sections (PDF detection only), start pages compared for every found section.

## 7. Dependencies

No new packages. `qpdf` in CI only, for drafting expected outlines.

## 8. Risks

| # | Risk | Mitigation |
|---|---|---|
| 1 | Heading detection finds too many headings (bold lead-ins, short bold lines in tables or forms) | The 15-word, punctuation and block-kind rules; precision is gated at 90% on the corpus; thresholds tuned there, never on one file. |
| 2 | Body style from the first 20 pages is wrong (a long cover section, a slide deck) | Measured on the corpus. If needed, the learning window grows to 40 pages for documents over 100 pages; the first chunk then waits for page 41 (still well within budget for PDF: under 1 s on the Nord). |
| 3 | Outline titles differ from the heading text ("Ch. 1" vs "Chapter 1: Getting started") | The entry still becomes a section on its page; only the start block falls back to the page's first text block. |
| 4 | An outline entry targets the page before the heading (some writers point to the previous page's bottom) | Accepted: start page is the target page, as the viewer shows it. Measured in the report. |
| 5 | Changing PDF and DOCX output breaks ST-02 and ST-03 checks (the macOS comparison, corpus reports) | Text and pages don't change, only `kind` and `section`. The comparison job compares text, so it stays green; the corpus reports are rerun and must give the same text scores. |
| 6 | Running header detection misses headers that start after page 20 | The later-page rule (4.4) and the "same title as an open section" rule; measured on the corpus. |

## 9. Out of this plan

- The UI for sections (ST-11, ST-16). Header and footer removal (ST-06).
- Sections from a printed table of contents.
