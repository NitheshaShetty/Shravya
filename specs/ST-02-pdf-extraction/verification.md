# ST-02 verification against spec section 8 (task I4)

Extractor 0.8.0. CI evidence is from the `extract` workflow, run 46569667821
(commit `2944675`): tests on Linux and macOS, the corpus report, and the
Linux and macOS comparison all passed.

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | `Extractor` interface with typed errors and progress, usable by ST-03 and ST-04 unchanged | **Met** | `lib/src/extractor.dart`: `Extractor`, `ExtractionSink`, `ExtractionProgress`, `ExtractionException` with `ExtractionErrors`. Nothing in it is specific to PDF. |
| 2 | A PDF extractor implements it, and its map passes ST-01 validation for every text-based corpus document | **Met** | `PdfExtractor`. The corpus report runs with `validateOutput: true`: all 20 corpus PDFs extract with no errors (18 Latin, 2 Hindi). Report line "Passes ST-01 validation 18/18 PASS". |
| 3 | 120-page PDF: pages 1 to 120 match, and a block from page 42 has `page: 42` | **Met** | Test "AC3: 120 pages, every block on its own page, page 42 is page 42". Corpus: "Correct page 100.0%". |
| 4 | Page labels (cover, roman preface, arabic) match the viewer | **Met** | Tests "AC4: page labels match the PDF (none, i, ii, 1, 2)" and "C2 page labels follow the PDF". Corpus: "Labels 100.0%". |
| 5 | An image-only page has `hasText: false` and no blocks | **Met** | Test "AC5: an image-only page has hasText false and no blocks". Also "a scanned document completes and is flagged likelyScanned". |
| 6 | A paragraph across a page break is split, and the first half has `continues: true` | **Met** | Test "AC6: a paragraph across a page break is split, first half continues". D6 tests. Corpus: false continues 0.00 per 100 pages. |
| 7 | The corpus exists with ground truth, and the section 6 thresholds are met | **Met** | 20 PDFs with hand-checked ground truth in `corpus/pdf`. All section 6 thresholds pass: completeness 99.7%, single-column order 100%, multi-column order 100%. History in `corpus/results/tuning.md`. |
| 8 | Budgets met on the Nord (release build), recorded for the Pixel 10a, iOS correctness checked, iOS performance pending | **Met** | Nord, release build: first chunk at most 1.15 s, 120 pages in 0.98 s, peak memory at most +116 MB, so every budget passes. Pixel 10a recorded, also passing. All in `corpus/results/performance.md`. iOS: see the note below. |
| 9 | Never blocks the UI, cancel within 1 s, progress per page, no network | **Met** | `IsolateExtractor` runs all work in a background isolate. Tests: "cancel stops within 1 s, aborts, and never completes", "cancel mid-way through 1,000 pages, in the background isolate", "progress is reported once per page, 1 to N". CI step "No network code in the package". |
| 10 | Each section 7 error comes from at least one test file | **Met** | Group "AC10: every error code": `pdf.corrupted` (not a PDF, truncated), `pdf.tooLarge` (bytes, pages), `pdf.encrypted` (qpdf fixture), `pdf.unsupported`, `extract.cancelled`. |

## Note on criterion 8 (iOS)

The spec says iOS correctness is checked "on the simulator". What runs
instead:

- **The package tests and the corpus run on macOS**, with the Apple build of
  PDFium. CI fails if the text differs from Linux on any checked page. All 32
  pages match.
- **`bench-ios.yml` builds the bench app for the iOS simulator.** This proves
  PDFium links into an iOS app, but the extractor is not run inside the
  simulator.

Running on the simulator needs a Mac. The macOS comparison uses the same
PDFium code on Apple hardware, and tasks G4 already records it as the iOS
check. H3 accepted this as a small change from the spec wording.

## Decision

H3, 2026-12-01: ADR 0001 confirmed, and the iOS check above accepted.

## Follow-up, 2026-12-03: a stricter page check

The corpus report's "correct page" check counted a page as right when 90% of
its expected letters appeared in order anywhere on it. A long page of other
text can pass that (found in ST-03). The check now also needs 90% of each
expected paragraph's words on that page (`startsOnPage` in
`shravya_extract_core`, matched as letters and digits, so spacing and
punctuation don't count; order is scored separately).

Checked against the corpus: all 32 hand-checked pages pass, and each page's
paragraphs checked against another page's text fail on all 32. So ST-02's
"correct page: 100%" stands, now on a check that tells right from wrong.
