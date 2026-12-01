# ST-02 · PDF extraction with page map: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved) |
| **Plan** | [plan.md](plan.md) (approved 2026-11-30) |
| **Status** | Done, 2026-12-01. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group with the message prefix `ST-02:`.

`pkg/` means `packages/shravya_extract/`. **(you)** marks steps that need you: a phone, an install, or a judgement call.

---

## A. Spike: prove the toolchain end to end (the gate)

Nothing in groups C to H starts until A5 passes.

- [x] **A1. Scaffold the package.** Create `pkg/` as a pure-Dart package with SDK `^3.14.0`. Add dependencies: `pdfium_dart`, `crypto`, `unorm_dart`, `shravya_contracts` (path), and dev dependencies `pdf`, `test`, `lints`. Add a CI workflow `.github/workflows/extract.yml` on `ubuntu-latest` that runs format, analyze and test in `pkg/`.
  - **Check:** CI is green with an empty test.
- [x] **A2. Minimal reader.** Write `pdf/pdfium_reader.dart` with: open a file, page count, and characters (Unicode value and box) for one page. Add a test that generates a 3-page PDF with `package:pdf` and reads back "Page 1"…"Page 3".
  - **Check:** the test passes in Linux CI.
- [ ] **A3. (you, optional) Windows build tools.** (Not done, optional: tests run in CI instead.) Install Visual Studio Build Tools with the "Desktop development with C++" workload, so desktop tests also run on your machine.
  - **Check:** `dart test` in `pkg/` passes locally. If you skip this, desktop tests run in CI only.
- [x] **A4. Bench app skeleton.** Create `tools/extract_bench/` as a Flutter app depending on `shravya_extract` and `pdfium_flutter`. It has one button: extract a bundled sample PDF **in a background isolate**, then show the page count, the text of page 1, and the time taken.
  - **Check:** it builds for Android (`flutter build apk --release`) and for the iOS simulator.
  - **Note (2026-11-30):** iOS builds need a Mac, and this machine is Windows. The iOS simulator build runs in a macOS CI job (`bench-ios` in `extract.yml`). The package tests also run on macOS in CI, using the Apple build of PDFium.
- [x] **A5. Gate: run on real devices. (you)** (Covered by the release-build runs on both phones in G2 and G3.) Connect the OnePlus Nord 5G with USB debugging. Run `flutter run --release -d <nord>` and press the button. Repeat on the Pixel 10a. iOS: the macOS CI build must pass (no Mac or iPhone available for a run).
  - **Check:** correct text on both phones, with extraction off the main thread, and a green `bench-ios` job.
  - **Results:**
    - **2026-12-01, OnePlus Nord (AC2001, Android 12, arm64, release build over wireless debugging):** passes. The bundled 20-page PDF opened in 5 ms, the text of all 20 pages took 126 ms, and the total including starting the isolate was 136 ms. The page 1 text was correct.
    - The first run failed with "object is unsendable". The bench app's isolate closure captured the screen's state. It was fixed by starting the isolate from a top-level function, and the same rule applies to the real app.
    - `bench-ios` is green.
    - **Pixel 10a:** pending.
  - **If this fails:** stop. Try the fallback in plan section 8 (`pdfrx` packaging), and record the outcome before continuing.

## B. Interface and shared pieces

- [x] **B1. `extractor.dart`.** `Extractor`, `ExtractionInput`, `ExtractionOptions` (`maxBytes` 50 MB, `maxPages` 2000, `chunkPages` 20), `ExtractionSink` (`addChunk`, `complete`, `abort`), `ExtractionProgress`, `ExtractionResult`, `ExtractionReport`, and `ExtractionException` with the 5 codes (plan 4.1).
- [x] **B2. `cancel.dart`.** A `CancelToken` with `cancel()`, `isCancelled`, and `throwIfCancelled()`, which throws `extract.cancelled`.
- [x] **B3. `isolate_runner.dart`.** `IsolateExtractor` wraps an `Extractor`. It uses a long-lived isolate and a job queue that runs one job at a time, forwarding chunks, progress, the result, errors and cancellation across ports.
- [x] **B4. Interface tests with a fake extractor.** Check that chunks arrive in order before `complete`; that `abort` is called on error and on cancel; that progress runs from page 1 to N; and that queued jobs run one at a time.
- [x] **B5. `fingerprint.dart`.** Streaming SHA-256 in 1 MB reads, as `sha256:<hex>`.
  - **Check:** matches `sha256sum` on a fixture.
- [x] **B6. `text/normalize.dart`.** NFC, ligatures U+FB00 to U+FB06, unmapped-character dropping with a count, and whitespace (plan 4.5).
  - **Check:** table-driven tests, including "ﬁnal" → "final", NFD "é" → NFC, U+FFFD dropped and counted, and a private-use character dropped.
- [x] **B7. `text/language.dart`.** The `en`, `hi`, `unknown` detector (plan 4.7).
  - **Check:** English prose gives `en`, Hindi gives `hi`, French gives `unknown`, and fewer than 50 letters gives `unknown`.

## C. Full PDFium reader

- [x] **C1. Character attributes.** For each character: font size, font weight, render mode, fill colour and alpha, angle, and box. Plus the page's crop box and rotation.
- [x] **C2. Document info.** Page labels (`FPDF_GetPageLabel`), metadata title, and form type.
- [x] **C3. Errors.** Map PDFium errors to `pdf.encrypted`, `pdf.corrupted` and `pdf.unsupported` (plan 4.8). Check the size limit before opening.
- [x] **C4. Filters before layout.** Drop invisible text, white text on no background, text outside the crop box, and fake-bold duplicates. Convert boxes for rotated pages (plan 4.3).
  - **Check for C1 to C4:** tests on generated PDFs with rotated pages (90° and 180°), invisible text, white text and off-page text. Duplicate-draw is tested with synthetic characters.
  - **Done 2026-12-01:** 47 tests pass on Linux and macOS. Findings:
    - PDFium already merges a glyph drawn twice in the same place, so our duplicate filter is a safety net.
    - `package:pdf` leaves the invisible render mode switched on after use, which the test fixture now allows for.
    - Encrypted-PDF and XFA tests move to E3, where those fixture files are made.

## D. Layout (unit tests on synthetic characters, no PDFs)

- [x] **D1. Characters to words.** Splits at spaces and at gaps over 0.25 × font size.
  - **Check:** text drawn one character at a time joins into words, with no "w o r d s".
- [x] **D2. Words to lines.** Groups by baseline within 0.5 × font size and orders each line by x.
  - **Check:** superscripts and subscripts stay on their line.
- [x] **D3. Columns and reading order.** Gutter detection, regions split by full-width lines, and reading order.
  - **Check:** 1, 2 and 3 columns; 2 columns under a full-width title; and a page with no gutter.
- [x] **D4. Lines to blocks.** Split on gaps, font changes, indents, list markers and heading-like lines. Detect `listItem`.
  - **Check:** paragraphs, bullet and numbered lists, and a bold heading become its own block.
- [x] **D5. Tables.** Detect 3 or more aligned columns across 3 or more lines, giving one block per row with cells joined by ", ".
  - **Check:** a 4 × 3 table gives 4 row blocks in order. Ordinary paragraphs are not detected as tables.
- [x] **D6. Paragraphs across pages.** Implement the rule in plan 4.6, skipping blocks that are only numbers or roman numerals, or 3 characters or fewer.
  - **Check:** set when the next page continues in lower case; not set after a full stop; set when a page number sits between the two halves.
- [x] **D7. Font side record.** Keep the dominant font size and weight per block, outside the ST-01 map, for ST-05.
- **Group D done 2026-12-01:** 72 tests pass on Linux and macOS, 25 of them for layout.
  - **Added rule:** a table also needs short cells (4 words or fewer, by median). Otherwise three-column text, whose rows also have three aligned pieces, was read as a table.
  - **Thresholds:** they are the starting values from plan 4.4, plus a segment split at gaps over 2 x font size. They are tuned against the corpus in H1.

## E. The PDF extractor

- [x] **E1. `pdf_extractor.dart`.** The page loop calls the reader, then filters, then layout. Blocks get IDs `p<n>-b<i>`, `section: null`, `role: body`. Each chunk goes to the sink as soon as its 20 pages are done. Then the manifest: title, language, totals, labels, `hasSections: false`. Progress is reported per page, and cancel is checked between pages and every 200 characters.
- [x] **E2. Self-validation.** In debug and test builds, run `validateDocument` on the output and fail loudly if it reports any error.
- [x] **E3. Fixtures** in `pkg/test/fixtures/`, all made by us:
  - generated 120-page "This is page *n*";
  - generated paragraph split across a page break;
  - generated image-only page;
  - a LibreOffice-made labels PDF: cover, i, ii, then 1, 2, 3;
  - a `qpdf`-encrypted copy;
  - a truncated file (corrupted);
  - an unsupported-security or XFA sample if one is openly available, otherwise a security-handler fixture.

  A `pkg/test/fixtures/README.md` says how each one was made.
- [x] **E4. Acceptance tests.**
  - Page 42 of the 120-page file has `page: 42` (spec acceptance criterion 3).
  - Labels match exactly (4).
  - The image-only page has `hasText: false` and no blocks (5).
  - The split paragraph gives `continues: true` (6).
  - Every error code is produced (10).
  - A file over the size limit gives `pdf.tooLarge`.
  - A scanned-only file sets `likelyScanned`.
- [x] **E5. Cancel and memory tests.** Cancel during the 120-page file must stop within 1 s, call `abort`, and leave no `complete`. Peak RSS growth while extracting a generated 1,000-page PDF on desktop is recorded. The phone budget is checked in G.
  - **Check for E1 to E5:** `dart test` is green in CI, and every output passes ST-01 validation.
  - **Done 2026-12-01:** 91 tests pass on Linux (90 plus one skipped on macOS, which has no `qpdf`).
  - **Changes from the plan:**
    - **Fixtures are generated in test code** (`test/support/pdf_fixtures.dart`, one documented method each), not committed as binaries. Page labels use `package:pdf`, not LibreOffice. The encrypted PDF is made by `qpdf` at test time, and the Linux CI job installs `qpdf`.
    - **`pdf.unsupported`** is checked through the PDFium error mapping: no openly licensed XFA-only PDF was found.
    - **The word-gap threshold** was raised from 0.25 to 0.5 x font size. PDFium's tight glyph boxes made "page 1." come out as "page 1 ." (tasks D1).
    - **The cancel token now notifies the worker isolate immediately.** It used to poll every 50 ms, which let small documents finish before a cancel arrived.
    - **"Every 200 characters" cancel checks were not added.** A page is read in one native call that can't be interrupted, and pages take milliseconds.
  - **Desktop measurements:** 1,000 pages extract in 260 to 330 ms. RSS growth reads as 0 MB on the CI desktops, where test memory is already allocated, so the real memory check is on the phone (G2).

## F. Corpus and quality report

- [x] **F1. Folders.** Create `corpus/pdf/`, `corpus/pdf/ground-truth/` and `corpus/results/`. Add `corpus/local/` to `.gitignore`. Add a `corpus/README.md`.
- [x] **F2. Collect 20 or more openly licensed PDFs** across the spec 6 categories, including 2 Indic-script documents and 1 scanned document. Record the URL, licence and category in `SOURCES.md`.
  - **Check:** every file has a licence entry, and none is "all rights reserved".
- [x] **F3. Ground truth for the first 12 documents. (you help)** For each, 3 pages: the expected text in order, and the label. I draft from the PDF; you check the drafts against the PDF in a viewer and fix them.
- [x] **F4. `tool/corpus_report.dart`.** Runs every PDF in `corpus/pdf/` (and `corpus/local/` when present). Scores page-correctness, completeness (LCS), reading order, labels and validation (plan 5). Writes `corpus/results/report.md`, without the local files.
- [x] **F5. CI job** on Linux that runs the corpus report and uploads it as an artifact.
- [x] **F6. Ground truth for the remaining documents** (20 PDFs with checked ground truth.) (up to 20 or more), while tuning in group H.
- **Group F status, 2026-12-01:**
  - **F2 is partly done:** 13 of at least 20 PDFs (reports 3, papers 3, slides 3, manual 1, book 1, Hindi 1, scanned 1). Still needed: 2 manuals, 1 report, 1 long book, 1 Hindi document.
  - **F3:** done for all 13 PDFs. Diagram pages keep only their captions; three papers and two slide decks use 1 or 2 pages where the other pages are mostly tables or figures.
  - **Checking method (agreed):** CI renders each page with `pdftoppm`; Claude checks each Poppler draft against the image; you spot-check.
  - **Report and tooling:** CI also uploads our extracted text per checked page, for diagnosis.

## G. Performance on devices

- [x] **G1. Complete the bench app.** Bundle the 120-page fixture plus 5 corpus PDFs, including the longest. Measure, per file: time to the first chunk, total time, and peak RSS growth (sampled every 100 ms). Show the results and export them as JSON.
- [x] **G2. Run on the OnePlus Nord 5G, the reference phone. (you)** Release build, 3 runs each, record the median.
  - **Check:** first chunk ≤ 2 s, 120 pages ≤ 15 s, memory ≤ 150 MB (spec 4.6).
- [x] **G3. Run on the Pixel 10a. (you)** Record the numbers.
- [x] **G4. iOS.** Correctness only: the package tests and corpus run on macOS in CI and match the Linux outputs. A run on a real iOS device and iOS performance are recorded as pending until a Mac or iPhone is available.
- [x] **G5. Results** go into `corpus/results/performance.md`.

## H. Tuning and the go or no-go check

- [x] **H1. Tune** (done at extractor 0.7.1; see `corpus/results/tuning.md`) the layout thresholds against the whole corpus, never against a single file. Rerun the report after each change, and keep a short tuning log in `corpus/results/tuning.md`.
- [x] **H2. Compare against spec 6.** (On the 13 tuning PDFs, all thresholds pass at 0.7.1: completeness 99.6%, correct page 100%, order 100% for single and multi-column, labels 100%, false continues 0, validation 12/12. Held-out check done on 7 new PDFs: 6 of 7 at 99 to 100%. The miss is the only three-column page (IRS Pub 17 p71, 48.8%: gutters narrower than the minimum gutter width). See `corpus/results/tuning.md`.) For Latin-script documents: every block on the correct page; labels 100%; completeness ≥ 98%; reading order ≥ 95% on single-column and ≥ 80% on multi-column pages; false `continues` ≤ 1 per 100 pages; validation 100%. Indic-script documents are reported only (spec Q1).
- [x] **H3. Decision. (you)** If all thresholds and budgets are met, record "ADR 0001 confirmed" in the ADR. If not, list the misses and decide with you: tune further, accept, or revisit ADR 0001 (an opt-in server extractor).

## I. Finish

- [x] **I1. No-network check.** A CI step fails if `pkg/lib` imports `package:http`, `dart:io`'s `HttpClient`, or `WebSocket`.
- [x] **I2. Package README.** What the package does, the interface, the setup prerequisites (C++ build tools on Windows), and how to run the corpus and the bench app.
- [x] **I3. Full local and CI run.** Format, analyze, test and the corpus report.
  - **Check:** all green.
- [x] **I4. Verify against spec section 8** (see `verification.md`), acceptance criteria 1 to 10, with evidence (test name, report line or performance file).
- [x] **I5. Close out.** Set ST-02 to **Done** in `docs/story.md` and in the spec, plan and tasks headers. Note issue #8 as partly done (PDF only; DOCX and TXT remain). Push.

---

## Estimated size

| Group | Effort |
|---|---|
| A | Small to medium (setup risk) |
| B | Medium |
| C | Medium |
| D | Large (the heart of the work) |
| E | Medium |
| F | Large (collecting and checking the corpus) |
| G | Small, plus device time |
| H | Medium, iterative |
| I | Small |
