# ST-06 · Text cleanup: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-03) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-03) |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group with the message prefix `ST-06:`. **Ask before pushing.**

Package shorthand: `core/`, `pdf/` (`packages/shravya_extract`), `docx/`, `txt/`.

**(you)** marks steps that need you: a phone, or a judgement call. PDF tests run only in CI (no C++ tools on this PC), so PDF checks need a push; I ask first.

---

## A. Shared: roles and references (plan 4.1)

- [x] **A1. `PendingBlock.role`** (settable, default `body`), written into the block by `ChunkAssembler`. A block whose role is not `body` starts no section, even if marked.
  - **Check:** core tests: a flagged block keeps its text and role in the chunk; a flagged block with a section mark opens no section. Existing core, DOCX and TXT tests pass.
  - **Done 2026-12-03:** `PendingBlock.role` (and `text` made settable, for hyphens across pages); `ChunkAssembler` ignores a section mark on a flagged block.
- [x] **A2. References.** `SectionTracker` says when a references section (References, Bibliography, Works Cited, Literature Cited; any case; numbering ignored) is open; `ChunkAssembler` gives the body blocks after its heading `role: reference`, up to the next section at the same or a higher level.
  - **Check:** core tests: a references section between two others; "7 References"; a sub-section inside references; the heading stays `body`. DOCX builder fixture with a References heading. DOCX version 0.3.0.
  - **Done 2026-12-03:** `SectionTracker.inReferences` and `isReferencesTitle`; DOCX test with a References heading; DOCX 0.3.0. Core 114, DOCX 127, TXT 71 tests pass.

## B. Shared: text helpers (plan 4.2, 4.3)

- [x] **B1. `isPageNumber`** in `core/lib/src/text/hyphens.dart`: `12`, `Page 12`, `page 12 of 120`, `12 / 120`, `- 12 -`, `[12]`, roman numerals, Devanagari digits.
  - **Check:** a table test of at least 20 cases, including "2024 Annual Report", "Page 12 shows" and "Chapter 12" (not page numbers).
  - **Done 2026-12-03:** `isPageNumber` in `core/lib/src/text/hyphens.dart` (also "Pg. 4", "p. 7", "पृष्ठ 5"); 30 cases.
- [x] **B2. `joinLines` and `joinAcrossPages`.** The rules of plan 4.3.
  - **Check:** table tests: "docu-"/"ment", "non-"/"English", "COVID-"/"19", "e-"/"mail", a soft hyphen, a line ending "-" after a space (not joined), and across pages (fragment moved; next block emptied and dropped; next block starting with a capital: not moved).
  - **Done 2026-12-03:** `joinLines` (empty lines skipped) and `joinAcrossPages`; 15 cases.

## C. Margin classifier (plan 4.2)

- [x] **C1. `MarginClassifier`** in `core/lib/src/margins.dart`: keys per margin, page numbers, the 3-pages-and-half-the-stretch rule, odd and even pages.
  - **Check:** unit tests on synthetic pages: header on every page; on all but the first; chapter-changing headers; alternating left and right; a one-off margin note (body); a 2-page document (page numbers only); a footer of date and page number (footer, not page number).
  - **Done 2026-12-03:** `MarginClassifier` and `marginKey` in `core/lib/src/margins.dart`; 9 tests (also: a banner on 3 pages over a stretch of 21 stays body; chunk by chunk, earlier pages count).

## D. Extractors

- [x] **D1. TXT page numbers.** Page-number paragraphs get `role: pageNumber`. Version 0.3.0.
  - **Check:** TXT fixtures: "Page 12" and "- 12 -" lines between paragraphs (flagged); a paragraph "Chapter 12" (chapter, not page number); text completeness unchanged on the corpus (the books have no page-number lines).
  - **Done 2026-12-03:** a paragraph of at most 6 words that is a page number gets `pageNumber`; it does not end a run of chapter lines (contents lists with page numbers stay contents lists). TXT 0.3.0, 73 tests; the TXT corpus is unchanged (no page-number lines in the books).
- [x] **D2. PDF.** `LayoutBlock.text` uses `joinLines`; `joinAcrossPages` before `continues`; margin facts per block; `MarginClassifier` on each chunk's pages before it is sent (and at the end); no flag on a block ST-05 marked as a heading. Version 0.10.0.
  - **Check (CI):** PDF fixtures: a running header and footer with page numbers over 25 pages (flagged, body untouched); a split word inside a block and across a page; existing PDF tests pass; corpus text completeness at least as before; Linux and macOS text identical.
  - **Done 2026-12-03:** passes in CI. PDFium marks a line-end hyphen as U+0002 (handled). Outline matching now skips header/footer blocks (they were taken as section starts). Bands widened to 12%. A lone number is a page number only if alone in its band; "Title | 103" is a header/footer.

## E. Corpus and report (spec 6, plan 6)

- [x] **E1. Drafts in CI.** For each checked page: its blocks with position (top margin, bottom margin, body), draft role, and each line-end hyphen with the joined result; plus the page as an image. Artifact `corpus-report`.
  - **Done 2026-12-03:** CI artifact `corpus-report` has `cleanup-drafts/` (roles, margin, page image, poppler text per checked page). **Next (E2):** write `corpus/cleanup/pdf/*.json` from the drafts. Known misses to record: GRC slides "Glenn Research Center"/"Aeronautics Directorate"; NASA SE handbook footer "NASA SYSTEMS ENGINEERING HANDBOOK 49" is not in our blocks at all (check why); four-transformations template lines; USGS "STONE (DIMENSION)" (2-page header).
- [x] **E2. Expected roles by hand** in `corpus/cleanup/pdf/<file>.json`, each checked against the page image.
  - **Check:** all 32 checked pages covered.
  - **Done 2026-12-03:** `corpus/cleanup/make_expected.py` writes `corpus/cleanup/pdf/*.json` (32 pages, 56 flagged blocks, 212 hyphen joins). Roles: our draft checked against poppler's text and the page images, plus 5 misses added by hand (GRC slide template lines, NASA slide template, USGS commodity header). Hyphens from poppler's text only. The NASA handbook's footer is not in our blocks at all (never spoken; an ST-02 point).
- [x] **E3. Cleanup scoring** in `core/lib/corpus.dart` and a "Cleanup" part in the PDF corpus report: recall, precision, body words wrongly flagged, hyphens joined as expected.
  - **Check:** unit tests for the scoring; the report runs in CI.
  - **Done 2026-12-03:** `CleanupReport` in `core/lib/src/corpus/cleanup_scoring.dart` (1 test); a "Cleanup" part in the PDF corpus report.

## F. Tuning and performance

- [x] **F1. Tune on the whole corpus** until the thresholds are met or the misses are understood; log in `corpus/results/cleanup-tuning.md`.
  - 2026-12-03: all four passed on the first run. One fix: a detected heading that is a repeating footer becomes a footer (GRC slide footers). Recall 91.1% → 94.6%, precision 100%, body words wrongly flagged 0%, hyphens 97.2%. ST-05 scores unchanged. 3 margin texts and 6 hyphens left, each understood.
- [x] **F2. Performance.** PC timing (compiled, median of 7) of the bench files against ST-05's version. **(you)** A Nord run if the PC shows more than 5%.
  - 2026-12-03: DOCX and TXT on the PC (compiled, median of 7, against `b9275de`): −3.5% to +2.7%. PDF cannot run on the PC, and separate CI jobs vary by −14% to +33%, so PDF was timed in one CI job, versions in turns (`pdf-timing.yml`): +3.5% in total; USGS +7.1%, +7.7%, +2.5% over three jobs, with no single step to blame. `joinLines` made linear on the way (it re-read the whole text for each line). You accepted it with no Nord run (Actions minutes 90% used). Details in `spec6-comparison.md`.

## G. Compare and decide

- [x] **G1. Compare against spec 6** in `spec6-comparison.md`.
  - 2026-12-03: every threshold met; speed accepted (F2).
- [x] **G2. Decision. (you)** If everything is met, ST-06 is done. If not: tune, accept, or change the approach.
  - 2026-12-03: all thresholds met; you accepted the speed result (F2). ST-06 is done.

## H. Close out

- [x] **H1. READMEs:** roles in the core, PDF, DOCX and TXT READMEs.
  - 2026-12-03: a "Cleanup (ST-06)" part in each.
- [x] **H2. Full CI run.** All green, including Windows and macOS.
  - 2026-12-03: run 47057793837 (`7fb6f8a`), every job green; no code changed since. No new run (Actions minutes).
- [x] **H3. Verify against spec section 8**, criteria 1 to 9, in `verification.md`.
  - 2026-12-03: 8 pass; criterion 8 (Nord) accepted without a phone run.
- [x] **H4. Close out.** ST-06 **Done** in `docs/story.md`, the spec, plan and tasks headers, and `CLAUDE.md`. Issue #8: close it if nothing else is tracked there (PDF, DOCX and TXT extraction, sections and cleanup all done), else comment. Push (after asking).
  - 2026-12-03: marked Done everywhere and pushed (ST-06 may be pushed freely). Issue #8: waiting for your answer.
