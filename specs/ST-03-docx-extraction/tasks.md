# ST-03 · DOCX extraction with approximate pages: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-01) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-01) |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group with the message prefix `ST-03:`.

Package shorthand:
- `core/` means `packages/shravya_extract_core/`.
- `pdf/` means `packages/shravya_extract/`.
- `docx/` means `packages/shravya_extract_docx/`.

**(you)** marks steps that need you: a phone, a Google account, or a judgement call.

---

## A. Split out the core package (the gate)

ST-02 must behave exactly as before. No DOCX code lands until A5 passes.

- [x] **A1. Create `core/`.** A pure-Dart package with SDK `^3.14.0`, depending on `shravya_contracts` (path), `crypto`, `unorm_dart` and `meta`. Move these from `pdf/lib/src/` with `git mv`, unchanged: `extractor.dart`, `cancel.dart`, `isolate_runner.dart`, `fingerprint.dart`, `text/normalize.dart`, `text/language.dart`. Move `pdf/tool/scoring.dart` to `core/lib/src/corpus/scoring.dart`, exported from `core/lib/corpus.dart`.
- [x] **A2. `pdf/` depends on `core/` and re-exports it.** Its public API stays the same: `package:shravya_extract/shravya_extract.dart` still exports everything it did. Update the imports inside `pdf/` and `pdf/tool/corpus_report.dart`. Move the tests for the moved files into `core/test/`.
- [x] **A3. Shared chunking.** Take the page-to-chunk assembly out of `PdfExtractor`'s `_Run` and into `core/lib/src/chunking.dart`: page infos, block IDs, chunk sending, word totals, the language sample and the `continues` hand-off. `PdfExtractor` uses it.
  - **Check:** `pdfExtractorVersion` stays 0.8.0, because the output must not change.
  - **Done 2026-12-01:** `ChunkAssembler` in core; PDF output unchanged.
- [x] **A4. CI.**
  - Add a `core` job (format, analyze, test) on Linux and **Windows**.
  - Point the no-network step at every package's `lib/`.
  - The `extract.yml` path filters include `packages/shravya_extract_core/**`.
  - **Done 2026-12-01:** `core` job on Linux and Windows; one no-network job checks every `packages/shravya_extract*`, verified to fail on a planted `HttpClient`.
- [x] **A5. Gate: ST-02 is unchanged.** (iOS build pending a macOS runner)
  - **Check:**
    - All `pdf/` tests are green on Linux and macOS.
    - `core/` tests are green on Linux and Windows, and run locally on this PC.
    - The corpus report is identical to the last one (`report.md` and every `extracted/` file, compared byte for byte, apart from the timing column).
    - The macOS comparison job is green.
    - The bench app still builds (`bench-ios` and a local `flutter build apk`).

  - **Result 2026-12-01:** passed apart from the iOS build.
    - `core` green on Linux and Windows (and locally on this PC); PDF tests green on Linux and macOS (after making PDF test files run one at a time: PDFium crashed when two test files used it at once).
    - Corpus report identical to ST-02's last run: all 32 extracted pages byte for byte, and `report.md` apart from timing. macOS comparison green.
    - Bench app: Android release build succeeds locally. `bench-ios` never got a macOS runner in 4 attempts (queued, then cancelled after 15 minutes); re-run it when a runner is free. The bench app's own code is unchanged.

## B. DOCX package and container

- [x] **B1. Scaffold `docx/`.** A pure-Dart package depending on `core/`, `shravya_contracts`, `archive` ^4.7.1, `xml` ^7.1.0. CI job `docx` on Linux, macOS and Windows: format, analyze, test.
  - **Done 2026-12-01:** CI job `docx` on Linux, macOS and Windows.
- [x] **B2. Test DOCX builder.** (Builder written and used by every test; your one-time LibreOffice check is pending.) Write `docx/test/support/docx_builder.dart`. It writes minimal valid DOCX files from a small Dart description: paragraphs with styles, runs (bold, hidden), lists, tables (gridSpan, vMerge, nesting), page and section breaks, rendered breaks, text boxes (`mc:AlternateContent` with Choice and Fallback), tracked changes, fields, footnote references, images, core and app properties.
  - **Check:** a built file opens in LibreOffice (you check once), and `archive` and `xml` read it back.
  - **Done 2026-12-02 (in CI, not by hand):** `tool/make_builder_sample.dart` writes a file with every builder feature, and the `docx-fixtures` workflow opens it in LibreOffice. LibreOffice first refused it: a footnote reference without a footnotes part. Word and our extractor accept that, LibreOffice does not. The builder now writes the footnotes, endnotes or comments part when the body refers to one. All text then comes through; LibreOffice recalculates the DATE field and clips the builder's size-less text box (expected, the extractor reads both from the XML).
- [x] **B3. `package_reader.dart`** (plan 4.1). Size check; first-bytes sniffing (ZIP, OLE with `EncryptedPackage` or `WordDocument`, other); main part found through `[Content_Types].xml`; Strict Open XML detection; zip-bomb limits (256 MB total, 100x ratio); reading one part at a time.
  - **Check:** one test per error:
    - `docx.corrupted`: a truncated ZIP, a ZIP without `document.xml`, and random bytes.
    - `docx.unsupported`: an OLE file with a `WordDocument` stream, and a Strict Open XML file.
    - `docx.tooLarge`: a generated zip bomb, and a file over the byte limit.
  - **Done 2026-12-01:** The main part is read once, in full and within the limits, and kept: stopping a part's decompression part-way (as the Strict check first did) breaks later reads of it. The zip-bomb cap is detected by a flag, because the inflater wraps our exception as "bad data".
- [x] **B4. Encrypted fixture.** (Pending, you: no LibreOffice on this PC. A synthetic OLE file with an `EncryptedPackage` stream covers the code path meanwhile.) Make a password-protected DOCX once with LibreOffice (Save As, "Save with password") and commit it under `docx/test/fixtures/`.
  - **Check:** it gives `docx.encrypted`.
  - **Done 2026-12-02 (in CI):** the `docx-fixtures` workflow saves the builder sample with a password through LibreOffice (UNO), checks it reopens only with the password, and checks it is OLE with an `EncryptedPackage` stream. Committed as `test/fixtures/password-protected.docx` (password `shravya`); its test gives `docx.encrypted`. 119 tests.

## C. Styles, numbering and the body

- [x] **C1. `styles.dart`.** Resolves style inheritance (`basedOn`) and `docDefaults`: font size, bold, spacing before and after, line spacing, keep-with-next, page-break-before and outline level. Matches heading styles by `w:name`.
  - **Check:** tests for a 3-level inheritance chain, a translated heading ID ("Überschrift1", named "heading 1"), Title, and an outline level set directly on a paragraph.
- [x] **C2. `numbering.dart`** (Q3). Abstract and concrete lists, levels, formats (decimal, lower and upper letter, lower and upper roman, bullet), level text with several placeholders (`%1.%2.`), start values, overrides and restarts.
  - **Check:** table-driven tests: "1.", "2.", "a)", "iv.", "2.3.", a restart after a new list ID, and no text for bullets and unknown formats.
  - **Done 2026-12-01:** Correction to the plan: as in Word, list IDs that share an abstract list continue one count unless a start override restarts it.
- [x] **C3. `body_reader.dart`** (plan 4.3). A single pass over the XML events, producing paragraph, table, break, section-end and text-box events. It covers:
  - runs, tabs, line breaks, symbols and non-breaking hyphens;
  - hidden runs (dropped);
  - `w:del` and `w:moveFrom` (dropped), `w:ins` and `w:moveTo` (kept);
  - field results kept, codes dropped;
  - hyperlinks, `w:sdt` content controls and smart tags read in place;
  - text boxes collected and sent after their paragraph, read from `mc:Choice` only;
  - counts of footnotes, endnotes, comments, equations and images;
  - a cancel checkpoint every 200 events.
  - **Check:** one fixture test for each item.
  - **Done 2026-12-01:** Cancel checkpoints are every 50 body items (paragraphs or tables) rather than every 200 XML events; the isolate test confirms cancel within 1 s.
- [x] **C4. `blocks.dart`.** Paragraph to block: kind (heading, listItem, paragraph), list number prefix, the heading level kept aside, `normalizeBlockText`, and no block for empty paragraphs.
- [x] **C5. Tables** (plan 4.5). One block per row, with cells joined by ", ". Handles gridSpan and vMerge, flattens nested tables, and emits one-row or one-column layout tables as paragraphs.
  - **Check:** fixtures for each case, as in spec 4.4.

## D. Pages

- [x] **D1. `section_props.dart`.** Page size, margins, gutter, header and footer distance, columns, orientation, break type. Each section's properties apply to the paragraphs before its `w:sectPr`.
  - **Done 2026-12-01:** Section settings come at the end of each section, so they are pre-scanned from the main part (already in memory) before the walk.
- [x] **D2. Explicit breaks.** Page break, page-break-before, and nextPage, oddPage and evenPage section breaks. Never a blank filler page. Two breaks in a row give an empty page with `hasText: false`.
  - **Check:** spec acceptance criterion 4.
  - **Done 2026-12-01:** As in Word, a page break ending a paragraph followed by a page-break-before paragraph leaves a page holding only the paragraph mark (no text).
- [x] **D3. Rendered mode.** Use `w:lastRenderedPageBreak` when present and consistent (at most about 1 per 40 words). A mid-paragraph break splits the block, with `continues: true` unless the split falls after a sentence end.
  - **Check:** spec acceptance criterion 5 (Word's page 12 gives `page: 12`) on a fixture.
  - **Done 2026-12-01:** Word also marks the first line of a page started by an explicit break; such a rendered break on a page with no text yet is ignored. Single-page Word files (no rendered breaks, `Pages` = 1 in app.xml) also count as Word layout.
- [x] **D4. `layout_model.dart`.** Block height from lines times line height, plus spacing. Characters per line from the usable width, average character width (Latin 0.5, Devanagari 0.6) and font size. Table rows use the tallest cell. Multiple columns are allowed for.
  - **Check:** unit tests with hand-computed values for an A4 and a Letter page, 11 pt and 12 pt, single and 1.15 spacing.
- [x] **D5. `paginator.dart`, estimated mode.** Includes:
  - a sentence splitter that knows common abbreviations;
  - the rule for a block that doesn't fit (move whole if under 15% of the page is left, or for headings and table rows; otherwise split at the last sentence end that fits);
  - keep-with-next for headings;
  - paragraphs longer than a page;
  - table rows that never split.
  - **Check:** spec acceptance criterion 6 and edge cases: one paragraph spanning several pages, a table longer than a page, and a landscape section.
  - **Done 2026-12-01:** Every split of one paragraph across pages gives `continues: true` on all but its last part (spec AC6).
- [x] **D6. `paginationMode` setting** (`auto`, `estimateOnly`) on the extractor's constructor.
  - **Check:** the same rendered-break fixture gives Word's pages in `auto`, and estimated pages in `estimateOnly`.

## E. The extractor

- [x] **E1. `docx_extractor.dart`.** Puts it all together:
  - container, then styles and numbering, then the body walk, then the paginator, then shared chunking and the manifest;
  - title (metadata, then the first Title paragraph, then the file name);
  - language (detector, then `w:lang` majority as a tie-break);
  - `pageKind: approximate` and `label: null`;
  - name `shravya-docx`, version 0.1.0;
  - `DocxExtractionResult` with heading levels, counts and the pagination mode used;
  - `likelyScanned` when there are images and fewer than 20 words.
- [x] **E2. Progress.** The page count is a running estimate (from `docProps/app.xml` words, else the current page), and the final value is exact. Document this on `ExtractionProgress`.
  - **Done 2026-12-01:** The running total is `Pages` from app.xml when Word wrote it, else words / 500, else the current page.
- [x] **E3. Acceptance tests (spec 8).** Criteria 1 to 7 and 11 on generated fixtures, each with `validateOutput: true`. Also: an empty document (one page, `hasText: false`), image-only (`likelyScanned`), mixed English and Hindi, tracked changes and hidden text.
- [x] **E4. Isolate tests.** The ST-02 isolate tests run with the DOCX extractor: chunks in order, abort on error, cancel within 1 s on a generated 120-page DOCX (about 60,000 words), and progress.
  - **Check:** green on Linux, macOS and Windows.

## F. Corpus

  - **Done 2026-12-01:** 104 DOCX tests pass locally on Windows.
- [x] **F1. Collect openly licensed DOCX files.** Sources and licences are listed in plan section 6. Record each file in `corpus/docx/SOURCES.md` with its URL, licence, producer (from `docProps/app.xml`) and category. The target is the spec 6 table: 12 or more files, with 5 or more saved by Word.
  - **Done 2026-12-01:** 10 Word-saved GOV.UK files (OGL v3), 2 of them over 160 pages; `corpus/docx/SOURCES.md`. No Microsoft Word on the dev machine, so all Word-saved files come from the web.
- [x] **F2. Google Docs exports. (you)** Paste 2 openly licensed texts (one with a table and lists) into Google Docs, then download each as DOCX. I'll pick the texts.
  - **Done 2026-12-02:** two corpus files opened in Google Drive, saved as Google Docs, then downloaded as DOCX: `google-docs-master-dfe-research-report-template.docx` (tables, lists, images) and `google-docs-work-capability-assessment-handbook-for-healthcare-professionals.docx` (long). The first download was the uploaded Word file unchanged (Drive's Office editing mode); "File → Save as Google Docs" first is needed. Google's files have no `docProps/app.xml` and no Word layout marks, so pages are always estimated. Estimate: 10 and 195 pages, the same as Word's count for the originals (LibreOffice: 10 and 206). Passage text checked against the LibreOffice rendering (16 of 16 paragraphs found).
- [x] **F3. LibreOffice files.** Save 2 openly licensed ODT documents as DOCX with LibreOffice (in CI, or locally if it's installed).
  - **Done 2026-12-01:** made in CI (`docx-libreoffice` workflow) by round-tripping two corpus files through LibreOffice 26.2 (DOCX to ODT to DOCX): `libreoffice-Blood_Compliance_Report_Guidance_Notes_2026.docx` and `libreoffice-LA_Self_Assessment_Tool.docx`. Producer LibreOffice, no Word marks; text identical to the source (same word counts). Passage text checked against the LibreOffice rendering.
- [x] **F4. Draft ground truth.** A CI step runs `pandoc` to draft text for 3 passages per file. Expected pages come from Word's rendered breaks where the file has them.
  - **Done 2026-12-01:** `tool/draft_ground_truth.dart` (independent DOM reader). Pages drafted from Word's record are unreliable (marks missing, none in contents): reported only (spec 6, decided).
- [x] **F5. Check ground truth. (you, with me)** (Text of 28 passages checked against the LibreOffice rendering. Pages: your Word-for-the-web check, `corpus/docx/word-web-checklist.md`, pending.) Check each draft against the file opened in Word or LibreOffice, and note the page for files without Word's breaks. I prepare a checklist per file.
  - **Done 2026-12-02:** you checked 18 phrases in 7 files in Word for the web (`word-web-checklist.md`, filled in). Added to the ground truth with `checkedInWord: true`, plus `wordWebPages` (the web total). Word for the web's totals differ from desktop Word's saved count on 4 of 7 files (LA 55 against 42). Results: Word's layout on the web page 4 of 18, estimate within ±1 page 10 of 18. Details in `spec6-comparison.md`. The report's page check was too loose (a character-level match against a whole page) and now looks for the passage's own text.
- [x] **F6. `docx/tool/corpus_report.dart`.** Writes `corpus/results/docx-report.md` using the shared scoring, plus page match and page distance (plan 5). Every Word-saved file is run twice (`auto` and `estimateOnly`). Runs in CI and uploads an artifact. Includes `corpus/local/*.docx` on your machine only.

## G. Performance on devices

  - **Done 2026-12-01:** `tool/corpus_report.dart` writes `corpus/results/docx-report.md`; `--drafts OUT.md` scores unchecked drafts.
  - **Fixed 2026-12-02:** the report was not actually run in CI. Added the `docx-corpus` job to `extract.yml` (artifact `docx-corpus-report`); `corpus/docx/**` now triggers the workflow.
- [x] **G1. Bench app.** Add DOCX files to `tools/extract_bench`: the generated 120-page DOCX plus 3 corpus files, including the longest. Add a format column. The JSON line stays `SHRAVYA_BENCH`.
  - **Done 2026-12-01:** `fixture-120-pages.docx` (committed, made by `tool/make_bench_fixture.dart`; 120 Word pages, 6 chunks) plus `LA_Self_Assessment_Tool` (tables), `Climate_Change_Agreements...` (166 pages) and the work capability handbook (195 pages, the longest). A DOCX isolate runs beside the PDF one; each JSON file entry has `format`. On the PC the fixture extracts in about 0.7 s.
- [x] **G2. Run on the OnePlus Nord 5G. (you)** Release build, 3 runs each, record the median. Use the GitHub pre-release route if you have no PC with you.
  - **Check:** first chunk ≤ 2 s, 120 pages ≤ 10 s, memory ≤ 150 MB (spec 4.6).
  - **Done 2026-12-02:** pre-release route, APK from `bfd7160`. All budgets met: worst first chunk 0.37 s, 120-page fixture 0.30 s in total, worst memory +9.7 MB. The longest file (191 pages) takes 0.81 s. In `corpus/results/performance.md` with the screenshot `bench-nord-docx.jpg`.
- [x] **G3. Run on the Pixel 10a. (you)** Record the numbers.
  - **Skipped 2026-12-02 (your decision):** the Pixel is recorded only, not gated, and the Nord met every budget by a wide margin. The temporary pre-release and its tag are deleted.
- [x] **G4. Results** go into `corpus/results/performance.md`, under a DOCX heading.
  - **Done 2026-12-02:** section "DOCX (ST-03 tasks G2 to G4)", Nord only.

## H. Tuning and decision

- [x] **H1. Tune the space model** against all the Word-saved files in `estimateOnly` mode, never against a single file. Things to tune: average character width, the line-height multiple, and the space allowed for headers and footers. Keep a log in `corpus/results/docx-tuning.md`.
  - **Done 2026-12-01:** `corpus/results/docx-tuning.md`. Estimate mean error 16% to 10%; 4 of 9 files within 10% of Word's count.
- [x] **H2. Compare against spec 6.** Every threshold, with the misses listed.
  - **Done 2026-12-02:** `spec6-comparison.md`.
- [x] **H3. Decision. (you)** If all thresholds and budgets are met, ST-03 is done. If not, list the misses and decide: tune further, accept, or change the approach.
  - **Decided 2026-12-02:** accept the misses, with one fix. Passage pages (checked in Word for the web) are reported, not gated, because Word for the web's layout differs from desktop Word's. Fix: when Word's marks give a total more than 10% and more than 1 page from Word's saved count, estimate instead; checked only up to 300 saved pages (a dry run of the layout costs one extra pass before the first chunk). MMR: 28 pages to 23 (Word: 20). Extractor version 0.1.1. 3 new tests (122 in all). Nord rerun with 0.1.1: worst first chunk 0.96 s (budget 2 s), see `performance.md`. The report's "estimate within 10%" now counts files by the ground truth's `wordLayout`, so MMR stays in it.

## I. Finish

- [x] **I1. READMEs.** Write `core/README.md` and `docx/README.md`, and update the `pdf/` README for the split.
  - **Done 2026-12-02:** `shravya_extract_core/README.md` and `shravya_extract_docx/README.md` written; the PDF README points to the core and the DOCX bench.
- [x] **I2. Full CI run.** Format, analyze and test in all three packages, both corpus reports, and the comparison job.
  - **Check:** all green, including Windows.
  - **Done 2026-12-02:** `extract` run 46917097187 on commit `5c4e86c`: every job green (Linux, Windows, macOS, both corpus reports, compare).
- [x] **I3. Verify against spec section 8**, criteria 1 to 11, with evidence, in `verification.md`.
  - **Done 2026-12-02:** all 11 met; criterion 8 with the misses decided (H3), criterion 9 on the Nord only (Pixel skipped by decision).
- [x] **I4. Close out.** Done 2026-12-02.
  - Set ST-03 to **Done** in `docs/story.md` and in the spec, plan and tasks headers.
  - Note issue #8: PDF and DOCX done, TXT remains.
  - Push.

---

## Estimated size

| Group | Effort |
|---|---|
| A | Small to medium (a refactor; the risk is breaking ST-02) |
| B | Medium |
| C | Large (most of the DOCX format handling) |
| D | Large (the page estimate is the core of the story) |
| E | Medium |
| F | Medium (finding openly licensed DOCX files) |
| G | Small, plus device time |
| H | Medium, iterative |
| I | Small |
