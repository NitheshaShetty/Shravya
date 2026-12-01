# Extraction performance (ST-02 tasks G2 to G5)

Measured with `tools/extract_bench`: release build, extractor 0.8.0, 6 PDFs,
3 runs each, median shown. Budgets from spec 4.6:

| Measure | Budget |
|---|---|
| First 20-page chunk ready | ≤ 2 s |
| 120-page PDF, whole document | ≤ 15 s |
| Peak extra memory during extraction | ≤ 150 MB |

## OnePlus Nord 5G (reference phone, Android 12) — G2

**Pending.** The budgets must pass on this phone.

| PDF | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | | | |
| acl-n19-1423-bert | | | | |
| irs-p17-federal-income-tax | | | | |
| usgs-mineral-commodity-summaries-2024 | | | | |
| nasa-systems-engineering-handbook | | | | |
| libreoffice-7.4-getting-started | | | | |

## Pixel 10a — G3

Run on 2026-12-01 from the release APK (`bench-0.8.0`, commit `65b3848`),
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
  one to watch on the Nord. Peak memory depends on the PDF's content (the USGS
  report has many charts and maps), not on CPU speed, so expect a similar
  figure there.

## iOS — G4

- **Correctness:** checked in CI (`extract.yml`) using the Apple build of
  PDFium on macOS. The package tests pass on macOS, and the corpus report runs
  on both macOS and Linux. The `compare` job fails if the extracted text of
  any checked corpus page differs between the two. First run (commit
  `2944675`, CI run 46569667821): all 32 checked pages identical on macOS and
  Linux, and all package tests pass on both.
- **Build:** `bench-ios.yml` builds the bench app for the iOS simulator, which
  proves PDFium links into an iOS app.
- **On a real iPhone:** pending until an iPhone or a Mac is available. That
  covers both the iOS performance budgets and a run on a device.
