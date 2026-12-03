# Extraction performance (ST-02 to ST-05)

Measured with `tools/extract_bench`: release build, extractor 0.8.0, 6 PDFs,
3 runs each, median shown. Budgets from spec 4.6:

| Measure | Budget |
|---|---|
| First 20-page chunk ready | ≤ 2 s |
| 120-page PDF, whole document | ≤ 15 s |
| Peak extra memory during extraction | ≤ 150 MB |

## OnePlus Nord 5G (reference phone, Android 12) — G2

Run on 2026-12-01 from the same release APK (`bench-0.8.0`, commit
`b66808c`), installed without a PC. Numbers are read from the app's screen
(`bench-nord.jpg`). **Every budget is met.**

| PDF | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | 0.18 s | 0.98 s | 0.8 MB |
| acl-n19-1423-bert | 16 | 0.43 s | 0.43 s | 5.3 MB |
| irs-p17-federal-income-tax | 142 | 1.15 s | 7.76 s | 9.1 MB |
| usgs-mineral-commodity-summaries-2024 | 216 | 0.91 s | 5.46 s | 116.0 MB |
| nasa-systems-engineering-handbook | 297 | 0.44 s | 5.33 s | 6.0 MB |
| libreoffice-7.4-getting-started | 516 | 0.65 s | 5.83 s | 45.4 MB |

| Budget | Worst on the Nord | Verdict |
|---|---|---|
| First chunk ≤ 2 s | 1.15 s (IRS) | PASS |
| 120 pages ≤ 15 s | 0.98 s (fixture) | PASS |
| Peak extra memory ≤ 150 MB | 116.0 MB (USGS) | PASS |

- Times are about 1.4 to 1.5 times the Pixel's.
- **Memory is the tightest budget.** The USGS report uses 77% of it. Memory
  was higher than on the Pixel, not the same as expected: USGS +116 MB against
  +95 MB, and LibreOffice +45 MB against +13 MB. A likely cause is the older
  Android 12 memory allocator, which returns freed memory to the system more
  slowly. Peak memory grows with what the pages contain (charts, maps), not
  with page count. A PDF heavier than USGS could go over 150 MB. Follow-up:
  look at what PDFium holds while it loads such pages, and add a corpus PDF
  that is heavier still.

## Pixel 10a — G3

Run on 2026-12-01 from the release APK (`bench-0.8.0`, commit `b66808c`),
installed without a PC. Numbers are read from the app's screen
(`bench-pixel-10a.png`). Recorded only, but every budget is met.

| PDF | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | 0.12 s | 0.70 s | 1.5 MB |
| acl-n19-1423-bert | 16 | 0.30 s | 0.30 s | 3.4 MB |
| irs-p17-federal-income-tax | 142 | 0.76 s | 5.26 s | 9.7 MB |
| usgs-mineral-commodity-summaries-2024 | 216 | 0.60 s | 3.90 s | 95.2 MB |
| nasa-systems-engineering-handbook | 297 | 0.29 s | 3.75 s | 5.6 MB |
| libreoffice-7.4-getting-started | 516 | 0.38 s | 4.09 s | 13.4 MB |

- Slowest first chunk: 0.76 s (IRS), against a 2 s budget.
- 120-page fixture: 0.70 s in total, against 15 s.
- Memory: the USGS report peaks at +95 MB, the only file far above the rest
  (the others stay under 14 MB). It is within the 150 MB budget, but it is the
  one to watch on the Nord (where it reached +116 MB).

## iOS — G4

- **Correctness:** checked in CI (`extract.yml`) using the Apple build of
  PDFium on macOS. The package tests pass on macOS, and the corpus report runs
  on both macOS and Linux. The `compare` job fails if the extracted text of
  any checked corpus page differs between the two. First run (commit
  `a52d7a3`, CI run 46569667821): all 32 checked pages identical on macOS and
  Linux, and all package tests pass on both.
- **Build:** `bench-ios.yml` builds the bench app for the iOS simulator, which
  proves PDFium links into an iOS app.
- **On a real iPhone:** pending until an iPhone or a Mac is available. That
  covers both the iOS performance budgets and a run on a device.

## DOCX (ST-03 tasks G2 to G4)

Measured with the same bench app, now also running the DOCX extractor
(`shravya-docx 0.1.0`) in its own background isolate: release build, 4 DOCX
files, 3 runs each, median shown. Budgets from ST-03 spec 4.6:

| Measure | Budget |
|---|---|
| First 20-page chunk ready | ≤ 2 s |
| 120-page DOCX, whole document | ≤ 10 s |
| Peak extra memory during extraction | ≤ 150 MB |

### OnePlus Nord 5G (reference phone, Android 12) — G2

Run on 2026-12-02 from the release APK built at commit `bfd7160`
(temporary pre-release `bench-st03-g2`), installed without a PC. Numbers are
read from the app's screen (`bench-nord-docx.jpg`). The last card is partly
hidden behind the Run button, but its numbers can be read. **Every budget is
met.**

| DOCX | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | 0.07 s | 0.30 s | 1.8 MB |
| LA_Self_Assessment_Tool | 42 | 0.28 s | 0.32 s | 5.0 MB |
| Climate_Change_Agreements_Operations_Manual | 165 | 0.34 s | 0.71 s | 9.7 MB |
| work-capability-assessment-handbook | 191 | 0.37 s | 0.81 s | 3.0 MB |

| Budget | Worst on the Nord | Verdict |
|---|---|---|
| First chunk ≤ 2 s | 0.37 s (handbook) | PASS |
| 120 pages ≤ 10 s | 0.30 s (fixture) | PASS |
| Peak extra memory ≤ 150 MB | 9.7 MB (Climate Change manual) | PASS |

- DOCX is much faster than PDF: the longest file (191 pages) takes 0.81 s,
  and memory stays under 10 MB. Reading the ZIP and the XML is cheap next to
  laying out PDF pages.
- The same run repeated the PDF files. Their times are within about 2% of the
  ST-02 run above (slightly faster), so the split into `shravya_extract_core`
  did not slow PDF down.

### OnePlus Nord, again after the H3 fix (extractor 0.1.1)

The H3 fix (ST-03 plan 4.4) lays a file with Word's layout out once from
Word's marks before sending anything, to check the total against Word's saved
page count. That adds one pass before the first chunk, for files of up to 300
saved pages. Run on 2026-12-02 from the release APK built at commit `eb8f429`
(temporary pre-release `bench-st03-h3`), read from the screen
(`bench-nord-docx-h3.jpg`). **Every budget is still met.**

| DOCX | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | 0.34 s | 0.57 s | 3.0 MB |
| LA_Self_Assessment_Tool | 42 | 0.41 s | 0.46 s | 7.7 MB |
| Climate_Change_Agreements_Operations_Manual | 165 | 0.81 s | 1.18 s | 5.5 MB |
| work-capability-assessment-handbook | 191 | 0.96 s | 1.40 s | 1.8 MB |

| Budget | Worst on the Nord | Verdict |
|---|---|---|
| First chunk ≤ 2 s | 0.96 s (handbook) | PASS |
| 120 pages ≤ 10 s | 0.57 s (fixture) | PASS |
| Peak extra memory ≤ 150 MB | 7.7 MB (LA toolkit) | PASS |

- The check costs about 3 ms a page on the Nord. At the 300-page limit the
  first chunk would be about 1.4 s, still under 2 s. Longer files skip it.
- The PDF cards in the same run are within the ST-02 range.

### Pixel 10a — G3

Not run for DOCX (decided 2026-12-02). The Pixel is recorded only, not
gated, and the Nord met every DOCX budget by a wide margin.

## TXT (ST-04 task H)

Same bench app and method, now also running the TXT extractor
(`shravya-txt 0.1.0`) in its own background isolate. Release APK built at
commit `0cb2312` (temporary pre-release `bench-st04-h2`), read from the
screen (`bench-nord-txt.jpg`). The two generated files are written on the
phone. The 49 MB file runs with the page limit raised to 30,000, to time
the largest allowed file size; with the normal limit of 2,000 pages it is
refused with `txt.tooLarge`.

| Measure | Budget (ST-04 spec 4.5) |
|---|---|
| First 20 pages ready | ≤ 1 s |
| 500,000-word TXT, whole document | ≤ 10 s |
| Peak extra memory, any TXT up to 50 MB | ≤ 150 MB |

### OnePlus Nord 5G (reference phone, Android 12)

Run on 2026-12-02.

| TXT | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| generated, 500,000 words | 1,323 | 0.12 s | 2.06 s | 5.3 MB |
| Moby Dick (`pg2701.txt`, 1.2 MB) | 549 | 0.10 s | 1.08 s | 2.1 MB |
| generated, 49 MB (page limit raised) | 26,431 | 1.39 s | 41.5 s | 13.9 MB |

| Budget | Worst on the Nord | Verdict |
|---|---|---|
| First chunk ≤ 1 s | 0.12 s on files that can be read; 1.39 s on the 49 MB file | PASS, except the 49 MB file (see below) |
| 500,000 words ≤ 10 s | 2.06 s | PASS |
| Peak extra memory ≤ 150 MB | 13.9 MB (49 MB file) | PASS |

- **The 49 MB file:** pass 1 reads all 49 MB before the first chunk, and so
  does the SHA-256 fingerprint. Together they take about 1.3 s on the Nord.
  The largest file that fits the 2,000-page limit is about 5 MB, where this
  costs about 0.1 s.
- Memory stays small because only the current page is held. The PDF and
  DOCX cards in the same run are within the earlier ranges.

## Sections (ST-05 task F2)

Run on the OnePlus Nord on 2026-12-03 from the release APK built at commit
`4c49751` (temporary pre-release `bench-st05-f2`, deleted), with sections
switched on in all three extractors (PDF 0.9.0, DOCX 0.2.0, TXT 0.2.0). Read
from the screen (`bench-nord-sections.jpg`). Budget (ST-05 spec 4.7): every
earlier budget still met, and whole-document time up by at most 10%.

| File | Before (ST-02 to ST-04 runs) | With sections | Change |
|---|---:|---:|---:|
| PDF fixture-120-pages | 0.96 s | 1.00 s | +4% |
| PDF acl-n19-1423-bert | 0.44 s | 0.46 s | +6% |
| PDF irs-p17-federal-income-tax | 7.83 s | 8.41 s | +7% |
| PDF usgs-mineral-commodity-summaries-2024 | 5.47 s | 5.58 s | +2% |
| PDF nasa-systems-engineering-handbook | 5.31 s | 5.49 s | +3% |
| PDF libreoffice-7.4-getting-started | 5.81 s | 6.20 s | +7% |
| DOCX fixture-120-pages | 0.57 s | 0.57 s | -1% |
| DOCX LA_Self_Assessment_Tool | 0.45 s | 0.46 s | +2% |
| DOCX Climate Change manual | 1.20 s | 1.19 s | -2% |
| DOCX work capability handbook | 1.45 s | 1.42 s | -2% |
| TXT generated, 500,000 words | 2.06 s | 2.55 s | **+24%** |
| TXT Moby Dick | 1.08 s | 1.26 s | **+16%** |
| TXT generated, 49 MB (page limit raised) | 41.5 s | 51.1 s | +23% |

- Every earlier budget is still met: worst first chunk 1.23 s (PDF), 0.14 s
  (TXT); 500,000 words in 2.55 s (budget 10 s); peak memory at most +107 MB.
- **TXT was more than 10% slower.** Cause: at every paragraph end, the TXT
  paginator rebuilt the paragraph's text to test it as a chapter line. Fixed
  in TXT 0.2.0 (same version, the output is unchanged): it looks back at most
  9 words and builds text only when the first word is a chapter word.
- **Checked on the PC** (compiled builds, median of 7 runs), the same file
  set before sections (ST-04, `33c727d`), as run on the Nord (`4c49751`), and
  fixed:

  | TXT | ST-04 | As on the Nord | Fixed |
  |---|---:|---:|---:|
  | 500,000 words | 1.75 s | 2.20 s (+26%) | 1.75 s (+0.4%) |
  | Moby Dick | 0.89 s | 1.07 s (+21%) | 0.90 s (+2.1%) |

  The PC showed the same slowdown as the Nord, and the fix removes it.
