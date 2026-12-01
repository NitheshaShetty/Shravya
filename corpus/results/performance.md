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

**Pending.** Recorded only (no budget check).

| PDF | Pages | First chunk | Total | Peak extra memory |
|---|---:|---:|---:|---:|
| fixture-120-pages | 120 | | | |
| acl-n19-1423-bert | | | | |
| irs-p17-federal-income-tax | | | | |
| usgs-mineral-commodity-summaries-2024 | | | | |
| nasa-systems-engineering-handbook | | | | |
| libreoffice-7.4-getting-started | | | | |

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
