# ST-07 · Empty, image-only and corrupted files: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-03) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-03) |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-07:`.

**Pushing:**
- Document-only pushes are allowed (you approved, 2026-12-03); they use no CI
  minutes.
- Pushes that change code start CI, so **I ask first**, and batch them while
  the Actions minutes are low.

Package shorthand: `contracts/`, `core/`, `pdf/` (`packages/shravya_extract`),
`docx/`, `txt/`.

**(you)** marks steps that need you: a phone, or a judgement call. PDF tests
run only in CI (no C++ tools on this PC).

---

## A. Contract 1.1 (plan 4.1)

- [x] **A1. Page `content` field** (`text`, `pictureOnly`, `blank`; optional) in the schema, `PageInfo` and the generated code; `schemaVersion` 1.1 accepted (any 1.x); new semantic rule (`content: text` needs a block on the page). Contracts 0.2.0.
  - **Check:** contracts tests pass; every 1.0 example still valid; a new invalid example (`text` with no blocks) fails with a clear message; a 1.1 example with all three values passes.
  - **Done 2026-12-03:** `PageContent` enum and `PageInfo.content` (left out of the JSON when null); schema enum; `page.contentMismatch`; PDF sample moved to 1.1 with `content` (page 4 `pictureOnly`), DOCX and TXT samples left at 1.0; invalid example `page-content-mismatch`; `page_content_test.dart`. Contracts 117 tests pass; core, DOCX and TXT unchanged.
- [x] **A2. ST-01 docs:** the field and a changelog line in the ST-01 spec and `contracts/README.md`.
  - **Check:** read through; examples updated.
  - **Done 2026-12-03:** ST-01 spec 4.2 and a changes table in section 7; contracts README coverage row.

## B. Core: page content, report, verdict (plan 4.2, 4.4)

- [x] **B1. `PendingPage.pictures`**; `ChunkAssembler` sets each page's `content` when its chunk is sent, and counts readable words (body and reference) and text characters. Maps say `schemaVersion: "1.1"`.
  - **Check:** core tests: a page of only a page number with pictures is `pictureOnly`, without pictures `blank`; a references-only page is `text`; content is right across chunk edges. Existing core, DOCX and TXT tests pass.
  - **Done 2026-12-03:** `addPage(pictures:)`; content set per page when its chunk is sent; `readableWords`, `readableChars`; `mapSchemaVersion = '1.1'` used by all three extractors and chunks. Tests in `verdict_test.dart` (B1 group).
- [x] **B2. `ExtractionReport`:** `readableWords`, `textChars`, `verdict`; `likelyScanned` removed (users updated).
  - **Check:** core, DOCX, TXT tests and the bench compile and pass.
  - **Done 2026-12-03:** report fields `readableWords`, `readableChars`, `pictures`; `ChunkAssembler.report()` builds it; `likelyScanned` removed. The verdict is a getter on `ExtractionResult` (`result.verdict`), computed from the map and the report, rather than a stored field. PDF corpus report column "Scanned" is now "Verdict". Core 189, DOCX 127, TXT 73 pass; PDF tests updated (checked in CI with D3).
- [x] **B3. `assess()`** with the spec's rules and the pages-without-text lists.
  - **Check:** a table test of every rule and every edge case in spec 5 that the core can express (empty, blank only, 80% picture pages, 79%, DOCX 19 and 20 words, 20% and 21% unmapped, references only).
  - **Done 2026-12-03:** `verdict.dart`. Three points made more precise than the spec: (1) `unreadableText` is checked **first**, because dropped characters make pages look empty; it needs at least 50 unmapped characters, and the share is of unmapped plus readable characters. (2) No readable words at all gives `scanned` when there are any pictures, else `empty`. (3) The PDF 80% rule also needs picture-only pages to be at least as many as blank pages, so a document of mostly blank pages is not called scanned.

## C. Core: messages and file type (plan 4.5, 4.6)

- [x] **C1. `messages.dart`:** `UserMessage` (key, title, what, todo); `messageFor(code)`, `messageForVerdict(...)`; `ExtractionErrors.all`; new code `docx.legacyDoc`.
  - **Check:** every code in `ExtractionErrors.all` and every verdict has a message; no message uses PDFium, ZIP, XML, encoding, isolate or parse; `extract.cancelled` has none.
  - **Done 2026-12-03:** `UserMessage`, `messageFor`, `messageForVerdict` (also lists picture-only pages: "Pages 4 and 9 have no text to read."); `ExtractionErrors.all` (14 codes) and `docx.legacyDoc`. An unknown code gets the "Something went wrong" message. `messages_test.dart`.
- [x] **C2. (you) Wording review.** I send you the full message list; you change or approve it.
  - **Check:** your approval.
  - **Done 2026-12-03:** approved as written; the list is in [messages.md](messages.md).
- [x] **C3. `sniffFormat()`:** pdf, docx, zipOther, ole, image, text; and the mapping from result to format.
  - **Check:** core tests with real bytes from repo files: a PDF named `.docx`, a DOCX named `.pdf`, a `.doc` header, a PNG and a JPEG, a ZIP of other files, junk before `%PDF-`, an empty file (text).
  - **Done 2026-12-03:** `sniff.dart`: `sniffFormat(path)` and `formatFor()` (another ZIP or a picture gives null: not a file the app reads). A ZIP is a Word file when its central directory lists a `word/` part; a cut-off Word file is recognised from its first bytes. `sniff_test.dart` (8 tests, real repo files under wrong names, hand-built ZIPs).

## D. Formats: pictures and codes (plan 4.3, 4.6, 4.8)

- [x] **D1. DOCX:** pictures per estimated page; `.doc` gives `docx.legacyDoc`. DOCX 0.4.0.
  - **Check:** builder fixtures: a picture-only page among text pages, a picture-only document (`scanned`), an empty document (`empty`); the `.doc` test now expects `docx.legacyDoc`. Run on the PC.
  - **Done 2026-12-03:** the paginator already knew which estimated page had a drawing; it now passes that to `addPage(pictures:)`. An OLE file with a `WordDocument` stream gives `docx.legacyDoc`. Extractor version 0.4.0. 129 DOCX tests pass on the PC. Note: a DOCX test needs 20 or more words to be `readable` when it has a picture (the DOCX scanned rule).
- [x] **D2. TXT:** verdict and page content through the shared code; empty and blank-only files. TXT 0.4.0.
  - **Check:** TXT tests on the PC: empty file and spaces-only file give `empty`, with all pages `blank`.
  - **Done 2026-12-03:** no TXT code change was needed beyond the version (0.4.0): B2 already sent the report through the shared code. Tests added: the empty and spaces-only files give `empty`, a `blank` page and 0 readable words; a long text file has only `text` pages and is `readable`. 74 TXT tests pass on the PC.
- [x] **D3. PDF:** picture check on pages without body blocks (image objects, also one level inside forms; more than 20 paths). Text characters counted. Fixtures: blank page, picture-only page, text PDF with picture pages, picture pages with page numbers, an owner-password PDF and an open-password PDF (qpdf). PDF 0.11.0.
  - **Check:** in CI (push, after asking): the fixture tests; the owner-password PDF reads; the open-password PDF gives `pdf.encrypted`.
  - **Code done 2026-12-03, waiting for CI:** `PdfPageText.pictures` is counted in the object loop the reader already runs for backgrounds, so top-level objects cost nothing extra. Form objects are opened (one level) only while no picture has been found yet. This differs a little from plan 4.3 (which checks only pages without body blocks); F2 will show whether it costs time. Fixtures: `pictureKinds` (text, blank, 30-line drawing, 2 rules, image inside a form, text) and `scannedWithNumbers(8)`; owner-password test with qpdf (skipped without qpdf). Fixtures checked on the PC with PyMuPDF. `package:pdf` 3.13.1 writes a form's page resource key without its slash; the fixture fixes the key. PDF 0.11.0.

## E. Broken files and fuzz (plan 4.7)

- [x] **E1. Shared generator** in `core/lib/src/testing/`: zero bytes, random bytes, cut at 10/50/90%, bytes changed in the middle, wrong-type swaps; DOCX-only cases (a ZIP that isn't Word, no main part, broken XML).
  - **Check:** core tests of the generator itself (sizes, seeds give the same files).
  - **Done 2026-12-03:** `testing/broken_files.dart`: `brokenCopies` (zero bytes, 4 KB random, cut at 10/50/90%, 64 bytes changed in the middle, another format's bytes), `brokenDocxCopies` (a ZIP of an e-book, no `word/document.xml`, the main part cut in half, tables nested 5,000 deep), `fuzzCopies`/`fuzzCopy` (replayable by seed and copy number), and a small stored-ZIP reader and writer. The zip bomb already has its own DOCX test. 5 generator tests; 206 core tests pass.
- [x] **E2. Broken-file tests** in DOCX, TXT and PDF, with the spec 4.4 table as the expected outcomes.
  - **Check:** DOCX and TXT on the PC; PDF in CI. 100% as expected, each within 10 s.
  - **DOCX and TXT done 2026-12-03, PDF waiting for CI:** `test/broken_files_test.dart` in each package. DOCX: 11 of 11 as expected (140 DOCX tests pass). TXT: 7 of 7 (zero bytes is `empty`; random bytes and a Word file are "not a text file"; cut copies stay readable). Each takes well under 10 s. **For G1:** tables nested 5,000 deep (and 200,000, tried once) are read normally, not "damaged or too large" as spec 4.4 says: the reader does not recurse, so nothing runs out. PDF: cut and changed copies may also end `empty` when PDFium recovers only pages without text.
- [x] **E3. Fuzz runner** (`fuzz` tag): 200 damaged copies per format from 3 files each, through `IsolateExtractor` with a 10-second limit; failures print seed and copy number.
  - **Check:** DOCX and TXT fuzz pass on the PC. Any `extract.internal`, hang or crash found is fixed, or written down for G2.
  - **Done 2026-12-03:** `testing/fuzz.dart` `runFuzz` (a new isolate after a hang; a copy whose file is still open afterwards also fails). `fuzz_test.dart` in DOCX (seed 701) and TXT (seed 702), tag `fuzz`, left out of a normal run by `dart_test.yaml`; run with `dart test -P fuzz` (about 6 s each). No crash, hang or `extract.internal`. Final outcomes: DOCX 198 damaged, 2 read; TXT 135 read, 64 `txt.encoding`, 1 `txt.unsupported`.
    - **Fixed (DOCX):** when `[Content_Types].xml` was damaged, the file was left open (4 of 200 copies). `DocxPackage.open` now closes it on any failure. Regression test with seed 701 copy 12.
    - **Fixed (TXT):** a UTF-8 file cut off inside its last character gave `txt.encoding` (41 of 66 cut-off Hindi copies). It is now UTF-8 when it already held whole multi-byte characters; the partial one is dropped. A Windows-1252 file ending in `é` still reads as Windows-1252.
    - **Fixed (generator):** the damage kind followed the copy number, so each source file got only one kind. It is now chosen at random.
    - **For G2:** a UTF-8 file with a few bad bytes in the middle gives `txt.encoding` (ST-04 Q1: not valid UTF-8 and not plain Windows-1252). Reading it with the bad bytes dropped would be kinder, but it changes an ST-04 decision.
- [x] **E4. PDF fuzz in CI:** a manual-start workflow (or a step in `extract.yml` behind the `fuzz` tag), run once.
  - **Check:** after asking (CI minutes): 100% end in success or a known code.
  - **First run 2026-12-03** ([run 47074582200](https://github.com/NitheshaShetty/Shravya/actions/runs/47074582200), Linux, 1 min 15 s): pushed with `[skip ci]`, then only this workflow started (user's choice). PDF tests: all pass, so D3 and the PDF part of E2 pass. Fuzz: 199 of 200 (142 read, 57 damaged), **1 `extract.internal`**: seed 703 copy 84, 2 KB cut out of the BART paper. MuPDF shows page 8 broken; our reader threw "PDFium could not load page" for it.
    - **Fixed:** a page PDFium can't load is now an empty page (`PdfPageText.damaged`), so the other pages are read (spec 4.4). Regression test in `broken_files_test.dart`. The fuzz runner now prints the error detail too.
    - The workflow is now `pdf-linux.yml`: PDF tests, the corpus report (F1) and the fuzz, in one Linux job.
  - **Second run 2026-12-03** ([run 47075798715](https://github.com/NitheshaShetty/Shravya/actions/runs/47075798715), Linux, 2 min 5 s; pushed with `[skip ci]`, user's go-ahead): all PDF tests pass (D3 and E2 done, copy 84 now `readable`); corpus report all PASS, verdict 20 of 20 (F1 done); fuzz 200 of 200 (143 read, 57 damaged). E4 done.

## F. Corpus and performance

- [x] **F1. Verdict column** in the PDF, DOCX and TXT corpus reports, gated: every file `readable`, except the scanned NASA index (`scanned`).
  - **Check:** DOCX and TXT reports on the PC; PDF in CI.
  - **DOCX and TXT done 2026-12-03:** a Verdict column and a gated row in both reports. DOCX 14 of 14 `readable`, TXT 10 of 10, both PASS; nothing else in the reports changed. PDF: the report already had the column; it now has a gated row (`scanned` for the file whose name says so, `readable` for the rest). Runs in `pdf-linux.yml`.
- [x] **F2. Performance.** DOCX and TXT on the PC (compiled, median of 7) against ST-06's version; PDF with `pdf-timing.yml`. **(you)** A Nord run if anything is over 5%.
  - **Check:** numbers in `spec6-comparison.md`.
  - **DOCX and TXT done 2026-12-03:** PC, compiled, median of 7, three rounds in turns, against `9fc5a81` (before ST-07 code). DOCX: fixture −2.9%, LA tool +1.9%, Climate manual −0.6%, handbook −1.7%. TXT: 500,000 words +3.9%, Moby Dick +3.4% (steady in all three rounds). All under 5%, so no Nord run is needed for these. PDF: not timed yet (`pdf-timing.yml` in CI, after asking).
  - **PDF done 2026-12-03:** run 47077562270, one Linux job against `9fc5a81`: +0.1% in total, each file −3.0% to +3.3%. No Nord run needed.

## G. Comparison and decision

- [x] **G1. Compare against spec 6** in `spec6-comparison.md`.
  - **Done 2026-12-03:** every measure PASS except PDF performance (not timed yet). One test added: a whole blank PDF (`empty`), to run in CI at H2. Two points for G2: deep nesting is read, not refused (note 1); text files with a few bad bytes give `txt.encoding` (note 3).
- [x] **G2. Decision. (you)** If everything is met, ST-07 is done. If not: fix, accept, or change the approach.
  - **2026-12-03, in part:** deep nesting read (accepted; spec 4.4 updated); bad bytes in text files keep the ST-04 rule. PDF timing started now; G2 closes once it is in.
  - PDF timing +0.1%: every measure in spec section 6 is met. Run 47077555389 also passed the blank-PDF test.

## H. Close-out

- [x] **H1. READMEs:** contracts (content field, 1.1), core (verdict, messages, file type, test kit), PDF, DOCX, TXT.
  - **Done 2026-12-03:** `contracts/README.md` already had the 1.1 content row (task A). Core: page content, verdict, messages, `sniffFormat`, `docx.legacyDoc`, the test kit. PDF: picture rule, verdict, damaged pages, owner passwords, `pdf-linux.yml`. DOCX: `docx.legacyDoc`, verdict replaces `likelyScanned`, fuzz. TXT: cut-off UTF-8, empty files, fuzz. Format and `analyze --fatal-infos` pass on every tracked file.
- [x] **H2. Full CI run.** All green, including Windows and macOS (after asking, for the minutes).
  - **Done 2026-12-03:** run 47080111233, every job green (macOS 1 min 3 s), `compare` passed.
- [x] **H3. Verify against spec section 8**, criteria 1 to 9, in `verification.md`.
  - **2026-12-03, written:** criteria 1 to 8 PASS. Criterion 9 (Linux and macOS text identical) waits for the full CI run (H2); tick this after it.
  - **Done 2026-12-03:** criterion 9 PASS (run 47080111233). All 9 criteria met.
- [x] **H4. Close out.** ST-07 **Done** in `docs/story.md`, the spec, plan and tasks headers, and `CLAUDE.md`. Issue #7: comment (ST-09 still uses it); issue changes need asking. Push (after asking).
  - **Done 2026-12-03:** ST-07 marked Done in `docs/story.md`, the spec, plan and tasks headers, and `CLAUDE.md`. Issue #7 comment and push after asking.
