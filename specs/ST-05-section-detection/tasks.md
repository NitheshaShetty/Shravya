# ST-05 · Section detection and fallback: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-02) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-02) |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group with the message prefix `ST-05:`. **Ask before pushing.**

Package shorthand: `core/`, `pdf/` (`packages/shravya_extract`), `docx/`, `txt/`.

**(you)** marks steps that need you: a phone, or a judgement call.

PDF code can't be tested on this PC (no C++ build tools for PDFium). Its tests run in CI, so PDF groups need a push to check; I ask first.

---

## A. Shared: the mark, the tracker, numbering (plan 4.1, 4.2)

- [x] **A1. `SectionStart` and the mark.** `PendingBlock` gains `SectionStart? startsSection` (title, level 1 to 3) and a settable `kind`.
  - **Check:** existing core, DOCX and TXT tests pass unchanged.
  - **Done 2026-12-02:** in `core/lib/src/chunking.dart`; `ChunkAssembler.pending` also lists the pages not yet sent, for PDF detection.
- [x] **A2. `SectionTracker`** in `core/lib/src/sections.dart`, used by `ChunkAssembler` when it sends each block: IDs `s1`, `s2`…, parents, the level rule (no jump of more than one level), titles cut at 120 characters with "…", start block and page, and each block's `section`.
  - **Check:** unit tests: nested levels 1-2-3-2-1; a jump 1 to 3 becomes 2; blocks before the first section get null; a long title is cut on a word boundary; a chunk boundary in the middle of a section.
  - **Done 2026-12-02:** `core/lib/src/sections.dart`; an empty title is never a section; a first section at level 2 becomes level 1.
- [x] **A3. `sectionNumbering`** in `core/lib/src/text/numbering.dart`: depth from "2", "2.1", "2.1.3", "Chapter 4", "Part II", "Book 3", "Appendix A", "अध्याय ४", Devanagari digits; null for ordinary text ("2 apples", "In 2024…").
  - **Check:** a table-driven test of at least 25 cases.
  - **Done 2026-12-02:** `sectionNumbering` and `isChapterLine` (the TXT rule) in `core/lib/src/text/numbering.dart`; 26 numbering and 10 chapter-line cases. Devanagari needed a Unicode-aware end check (`` does not see `४` as a digit).
- [x] **A4. Gate: nothing else changes yet.** No extractor marks blocks, so every map still has no sections.
  - **Check:** core, DOCX and TXT tests pass locally; the DOCX and TXT corpus reports are identical to the last ones, apart from timings.
  - **Done 2026-12-02:** core 82, DOCX 122, TXT 67 tests pass; DOCX and TXT reports identical apart from timings.

## B. DOCX (plan 4.5)

- [x] **B1. Mark Heading 1 to 3.** Build the manifest from the tracker. Version 0.2.0.
  - **Check:** builder fixtures: Title not a section; Heading 1, 2, 3 at levels 1 to 3; Heading 4 inside its level-3 parent; Heading 1 then Heading 3 gives level 2; a document with no headings has `hasSections: false`. Every block's `section` checked. All existing DOCX tests pass.
  - **Done 2026-12-02:** marks in the DOCX paginator's `_put` (only the first part of a split heading). `DocxExtractionResult.sectionSource`. 4 new tests; ST-03's AC3 test now expects sections. 126 tests. Corpus: all 14 files validate; from 0 sections (Blood) to 247 (SCM). The Google Docs copy of the handbook has 1 section against 88 in Word's: Google turned the custom heading styles into plain formatting, so this is the file, not the extractor.

## C. TXT (plan 4.6)

- [x] **C1. Chapter lines.** The paragraph-end item carries a chapter flag; the block becomes `heading` and is marked level 1. Build the manifest from the tracker. Version 0.2.0.
  - **Check:** fixtures "CHAPTER I.", "Chapter 12 The End", "अध्याय ४", "PART TWO" (not a match: no number), "Chapters are long." (not a match), a chapter line in line mode. A file without chapter lines has `hasSections: false`. All existing TXT tests pass.
  - **Done 2026-12-02:** in the TXT paginator. Two additions found on the corpus:
    - **Contents lists:** a run of 2 or more chapter lines in a row is a contents list, and its marks are taken back while the pages are still pending. Moby Dick went from 260 sections to 130.
    - **Titles:** an unbalanced closing bracket is dropped ("Chapter I.]" from Gutenberg's illustration markup).
    - A page that closed on a paragraph's last word left the next paragraph looking mid-paragraph; fixed.
    - 71 tests. Corpus: Pride and Prejudice 60 sections, Moby Dick 130.
    - **Known misses under the 8-word rule:** 5 Moby Dick chapters with long titles (9 to 16 words, 3 wrapped over two lines). A Christmas Carol's "STAVE I:" is not in the word list. Both go to G2.

## D. PDF (plan 4.3, 4.4)

- [x] **D1. Read the outline** (`pdf/lib/src/pdf/outline.dart`): depth 1 to 3, target pages through `GetDest` or the action's destination; drop entries outside the document, out of order, or duplicated; usable at 2 or more.
  - **Check (CI):** a test PDF with a 3-level outline, made in CI with qpdf or the fixture builder; a one-entry outline is not usable.
  - **Written 2026-12-02:** `PdfiumReader.outline()` (depth 3, loop guard, at most 5,000 entries). The kept-entries rules are in core `OutlineMarker` (tested locally). PDF fixture `withOutline` (made with the `pdf` package's `Outline` widget). Passed in CI (2026-12-03).
- [x] **D2. Outline matching.** Mark the block on each entry's page that best matches its title (make it `heading`), else the page's first text block; an entry on a page with no text waits for the next page with text.
  - **Check (CI):** corpus PDFs with outlines: every entry at depth 1 to 3 becomes a section on its target page.
  - **Written 2026-12-02:** `OutlineMarker.marksFor` in core, 3 local tests; PDF test with the fixture. Passed in CI (2026-12-03).
- [x] **D3. Heading detection.** The learning step over the first 20 pages (body style, running text, size ranks), then per-page classification; the rules of plan 4.4.
  - **Check (local):** unit tests on synthetic blocks, written so they need no PDFium (the detector takes plain block facts: text, size, weight, box, kind, page height). **(CI):** corpus papers and slides.
  - **Written 2026-12-02:** `HeadingDetector` in core (moved from the PDF package so it tests locally: the PDF package's tests need PDFium), 7 local tests. PDF fixtures `headingsNoOutline(25)` and `oneEntryOutline`. Passed in CI (2026-12-03).
- [x] **D4. Manifest from the tracker, version 0.9.0, report field.** ST-02's text must not change.
  - **Check (CI):** all PDF tests pass on Linux and macOS; the PDF corpus report's text scores are the same as before; the macOS comparison job is green.
  - **Written 2026-12-02:** `_SectionMarks` in the PDF extractor; version 0.9.0; `sectionSource`, `sectionsFailed`. The PDF package analyzes cleanly. Passed in CI (2026-12-03).

## E. Corpus (spec 6, plan 6)

- [x] **E1. `corpus/sections/make_expected.py`:** drafts expected lists for DOCX (headings from the XML) and TXT (chapter lines) locally, and for PDF outlines in CI (`qpdf --json`).
  - **2026-12-02:** DOCX and TXT drafted locally. Fixes found while checking: "TOC Heading" is not a section; headings inside tables and text boxes are not sections; a heading's title leaves out text-box text. TXT drafts use the books' real chapter headings (any length, wrapped titles joined, contents lists left out), so the long Moby Dick titles count as expected. PDF outlines are drafted in CI with qpdf (scratch folder, artifact `corpus-report`).
  - **Done 2026-12-03:** PDF outline lists from CI (qpdf), with the spec 4.2 rules (out-of-order and duplicate entries dropped) and control characters removed (some outlines hold a BEL). 9 PDFs with a usable outline.
- [x] **E2. Hand-written lists** for PDFs without an outline: the papers, the slides and the Hindi PDFs (level-1 headings at least), and `sections: []` for files with no sections.
  - **Check:** the spec 6 table is covered: 6 PDFs with an outline, 5 without but with headings, 1 with none, 4 DOCX with headings, 1 DOCX without, 2 TXT with chapters, 1 without, 1 Hindi.
  - **Done 2026-12-03:** the 5 ACL papers by hand (133 sections) from poppler's text (CI artifact), every numbering gap looked up. The scanned PDF: none. The Hindi PDFs and the slide decks are reported only (found counts). Every row of the spec 6 table is covered.
- [x] **E3. Section scoring** in `core/lib/corpus.dart` (found by level, page and title at 80%; recall, precision, start pages), and a "Sections" part in the PDF, DOCX and TXT corpus reports.
  - **Check:** unit tests for the scoring; the DOCX and TXT reports run locally, the PDF one in CI.
  - **Done 2026-12-02:** `section_scoring.dart` (`scoreSections`, `titlesMatch`, `SectionReport`) in core, 3 tests; a "Sections" part in all three reports, plus each PDF's found sections in the CI artifact. Title matching ignores leading numbering, accepts titles cut with "…", and needs short titles to be equal ("CHAPTER LX." never matches "CHAPTER LXI."). Now: DOCX 100%; TXT 96.9% (the 5 long Moby Dick titles).

## F. Tuning and performance

- [x] **F1. Tune detection on the whole corpus** (never one file) until recall and precision are at least 90%, or the misses are understood. Keep a log in `corpus/results/sections-tuning.md`.
  - **Done 2026-12-03:** 4 rounds, logged in `corpus/results/sections-tuning.md` (CI run 47019279018). PDF outlines 100%; detection on the 5 papers: recall 91.9%, precision 93.2%; start pages 99.9%, the 2 left being NASA appendices whose outline targets have no text: spec 5 moves the start to the next page with text, and the expected list now says so. Outline marks keep their exact depth. Linux and macOS section differences are reported, not gated (fonts not embedded).
- [x] **F2. Nord run. (you)** Release APK (pre-release route), then delete the release and its tag. Compare with the ST-02 to ST-04 numbers in `corpus/results/performance.md`.
  - **Check:** every earlier budget still met; whole-document time up by at most 10%.
  - **Done 2026-12-03:** pre-release `bench-st05-f2` (deleted). All earlier budgets met; PDF +2% to +7%, DOCX unchanged. TXT was +16% to +24%: the chapter check rebuilt each paragraph's text; fixed, and checked on the PC (+26% to +0.4%, same cause as on the phone). You decided the PC check is enough (no second phone run). `corpus/results/performance.md`.

## G. Compare and decide

- [x] **G1. Compare against spec 6** in `spec6-comparison.md`.
  - **Done 2026-12-03:** `spec6-comparison.md`. One miss: TXT chapter lines 97.4% (5 long Moby Dick titles). Also found and fixed on the way: Roman numerals of 7 or 8 letters.
- [x] **G2. Decision. (you)** If everything is met, ST-05 is done. If not: tune, accept, or change the approach.
  - **Decided 2026-12-03 (you):** raise the chapter-line limit to 20 words. TXT now 100%; every spec 6 threshold passes.

## H. Close out

- [x] **H1. READMEs:** sections in the core, PDF, DOCX and TXT READMEs.
  - **Done 2026-12-03:** a "Sections (ST-05)" part in the PDF, DOCX and TXT READMEs; the core README lists the section code.
- [x] **H2. Full CI run.** All green, including Windows and macOS.
  - **Done 2026-12-03:** `extract` run 47026764714 on commit `2eb3286`: every job green (Linux, Windows, macOS, all three corpus reports, compare). PDF sections: outlines 100%, recall 91.9%, precision 93.2%, start pages 100%. Linux and macOS section lists: 19 the same, 1 different (reported).
- [x] **H3. Verify against spec section 8**, criteria 1 to 10, in `verification.md`.
  - **Done 2026-12-03 (draft until H2):** `verification.md`, criteria 1 to 10 met.
- [x] **H4. Close out.** ST-05 **Done** in `docs/story.md` and the spec, plan and tasks headers. Close issue #8 if nothing else remains in it (PDF, DOCX and TXT extraction and section detection are then all done), or comment. Push (after asking).
  - **Done 2026-12-03.** Issue #8 stays open: ST-06 (text cleanup) is also tracked there.
