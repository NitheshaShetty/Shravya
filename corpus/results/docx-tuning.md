# DOCX page tuning log (ST-03 tasks H1 and F)

Measured against Word's saved page count (`docProps/app.xml`) on the 10 GOV.UK files in `corpus/docx`, never against a single file. LibreOffice's rendering (CI `docx-render`) is a sanity check only. All files: text completeness and reading order 100% on sample passages, and ST-01 validation 10/10.

## What Word records, and what it doesn't

Found on the corpus, 2026-12-01:

- Word does **not** always record a page mark (`w:lastRenderedPageBreak`): WCA page 21 has none, in plain text.
- There are **no marks inside a table of contents** (Climate: 162 contents paragraphs, WCA: 138, and no marks).
- When a **table row runs over a page**, Word marks the break in every cell: mid-text in one cell, and at the start of the next cell. A mark after text in a cell is that cell's next page; a mark at a cell's start is the row's start, or a companion of a boundary another cell already marks.
- Saved records can be **out of date**: Blood notes (1 mark for 11 pages); SCM (Word says 8 pages for 11,776 words; LibreOffice shows 45).
- **Contents page numbers** (`webHidden` runs) were being dropped: now kept.

## Changes, in order, with Word's layout ("auto")

| Change | MMR (20) | ASOEM (14) | Climate (166) | Toolkit (42) | DGSA (16) | DfE (10) | WCA (195) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Start: any break in a row starts the row's page | 25 | 14 | 159 | 40 | 16 | 10 | 184 |
| Row breaks judged against the whole row; rows split at Word's per-cell marks; pictures count as page content | 28 | 14 | 159 | 41 | 16 | 10 | 184 |
| Tables of contents estimated (no marks) | 28 | 14 | 164 | 42 | 16 | 10 | 188 |
| Section ends wait for text boxes anchored in the section's last paragraph | 28 | 13 | 164 | 42 | 16 | 10 | 189 |
| A missing mark is recovered after 1.5 pages of paragraph text without one | 28 | 13 | 166 | 42 | 16 | 10 | 197 |
| Tuned estimate (below), used by that safety net | 28 | 13 | 165 | 42 | 16 | 10 | 191 |

Within 2% of Word's count: 5 of 7. Misses: **MMR** (its own marks contradict its page count: even counting at most one boundary per table row gives 24), and **ASOEM** (one page short).

## Estimated pages (Word's layout ignored)

Settings searched over the whole corpus: average character width (0.44 to 0.50 of the font size), line height (1.10 to 1.22 of the font size), table cell padding, and paragraph spacing inside cells (no effect: these files put cell spacing in each paragraph's own style).

| Change | MMR | ASOEM | Blood | Climate | DAM | Toolkit | DGSA | DfE | WCA | Mean error |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Start (0.50, 1.17) | +30% | −14% | 0% | +11% | 0% | +40% | +31% | +10% | +10% | 16% |
| Best before structural fixes (0.46, 1.17) | +30% | −21% | 0% | +2% | 0% | +36% | +19% | 0% | +4% | 12% |
| + cell widths from the table grid (percentage widths had been read as twips) and in-line picture heights (0.46, 1.10) | +10% | −21% | 0% | −3% | −32% | −12% | +6% | +20% | −3% | 12% |
| + set row heights (`w:trHeight`) | +15% | −14% | 0% | −2% | −32% | −12% | +13% | +20% | −3% | 12% |
| **+ pictures on one line as tall as the tallest: now (0.46, 1.10)** | +15% | −14% | 0% | −2% | −32% | −12% | +13% | 0% | −3% | **10.1%** |

Each structural fix is right on its own, but each also removed an overestimate that had been hiding an underestimate elsewhere (the aerodrome manual, DAM, was "exact" only because too-narrow cells cancelled out its missing row content).

Within 10% of Word's count: 4 of 9 files (spec target: 8 of 10, that is 80%). The remaining misses are file-specific: forms with many fill-in tables (DAM −32%, the toolkit −12%, ASOEM −14%) come out short, while long tables with text-heavy cells (MMR, DGSA) come out long. Further settings would risk fitting these 10 files rather than DOCX in general.

## Open

- Passage pages checked in Word for the web (`corpus/docx/word-web-checklist.md`) are pending. They are the gated passage measure (spec 6).
- 2 Google Docs and 2 LibreOffice files (tasks F2, F3) are not in the corpus yet: those producers never record Word's layout, so they always use the estimate.
