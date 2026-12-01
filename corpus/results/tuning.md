# Extraction tuning log (ST-02 tasks H1)

Each change is measured against the whole corpus (`report.md`), never tuned to a single file.

| Version | Change | Mean completeness | Correct page | Order, 1 column | Order, multi-column |
|---|---|---:|---:|---:|---:|
| 0.1.0 | Starting values from plan 4.4 | 81.2% | 43.5% | 100.0% | 42.9% |
| 0.2.0 | Layout uses PDFium loose character boxes (advance width, full ascent to descent). A reported font size that disagrees with the box height by more than 2x is replaced by the box height. Word gap 0.3 x font size. Fixes scattered single letters on PDFs that set font size 1 and scale text with the text matrix (NIST SP 800-63-3: 73% to 99%). | 86.8% | 65.2% | 93.8% | 14.3% |
| 0.3.0 | Gutters found from word positions, and rows split where a gutter falls between words (paper gutters are only 1.5 to 2 x font size wide). Overlapping characters of one syllable or ligature stay in one word. Sentence-BERT: 55% to 100%. | 94.0% | 82.6% | 93.8% | 28.6% |

| 0.4.0 | A gutter may have up to 20% crossing text (full-width figure captions). Indic scripts keep tight glyph boxes (loose boxes split Devanagari clusters). The scorer matches repeated paragraphs in turn. Hindi back to 100%; BART 66% to 97%. | 96.1% | 87.0% | 100.0% | 57.1% |
| 0.5.x | Rows split when the next word clears part of the gutter (bullets sit in gutters). Tables detected within each column. Gutters with short segments on both sides are table gaps, not text gutters. | 96.6% | 87.0% | 100.0% | 85.7% |
| 0.6.0 | Only real lines of text (5 or more words) vote for gutters. Ligature letters ("ff", "ffi") kept: the duplicate check skips the preceding character. Invisible text over an image or filled area is kept (OCR layers, logos drawn as art). | 97.5% | 91.3% | 100.0% | 85.7% |
| 0.7.0 | The page is cut into horizontal bands at empty gaps over 2.5 x font size, and columns are found per band, so figure labels no longer hide the gutter of the text below. | 98.9% | 95.7% | 100.0% | 100.0% |
| 0.7.1 | Rows split where the gap between words contains the middle of the gutter (italic overhang, bullets). | **99.6%** | **100.0%** | **100.0%** | **100.0%** |

All spec section 6 thresholds pass at 0.7.1: labels 100%, false continues 0 per 100 pages, ST-01 validation 12/12, and Hindi (reported only) 100%.

## Caveat: tuned and measured on the same 13 PDFs

Every threshold was tuned against these documents, so the scores overstate quality on unseen PDFs. Before the go or no-go decision (H3), the remaining corpus PDFs (F2: 2 manuals, 1 report, 1 book, 1 Hindi, and more) are added **without further tuning**, and the report is read as a held-out check.

## Held-out check at 0.7.1 (7 new PDFs, no code changes)

Added after tuning: IRS Publications 15, 334 and 17, the USGS *Mineral Commodity Summaries 2024*, two ACL papers (2022, 2023) and a Hindi Wikipedia page. Ground truth was checked against page images in the same way as before. No extraction code changed before these scores were read.

| PDF | Completeness | Correct page | Order |
|---|---:|---|---|
| acl-2022-long-1 (2 columns) | 100.0% | yes | yes |
| acl-2023-long-1 (2 columns) | 99.6% | yes | yes |
| irs-p15 (2 columns) | 100.0% | yes | yes |
| irs-p334 (2 columns, table, worked examples) | 99.3% | yes | yes |
| usgs-mcs-2024 (report) | 100.0% | yes | yes |
| hi-wikipedia-taj-mahal (Hindi, reported only) | 99.3% | yes | yes |
| **irs-p17 page 71 (3 columns)** | **48.8%** | no | no |

**All 20 PDFs together, latin script:** correct page 96.7% (FAIL, target 100%), labels 100%, mean completeness 98.0% (on the threshold), order 100% single column and 92.3% multi-column, false continues 0, validation 18/18.

**Finding:** 6 of 7 unseen PDFs score 99 to 100%. The one miss is the corpus's only **three-column** page. Its three columns are interleaved line by line, so no gutter was detected. Pub 17's gutters look narrower (about 10 to 12 pt) than the minimum gutter width (the larger of 2% of the page width and one font size), but this has not been verified yet. The fix belongs in a separate, recorded step after this check, and must be re-measured on the whole corpus.

## 0.8.0: narrow three-column gutters (after the held-out check)

**Change:** the minimum gutter width went from max(2% of page width, 1 x font size), about 12 pt, to max(0.8 x font size, 6 pt). IRS Publication 17's three-column gutters measure 9 to 12 pt on the rendered page. False gutters are still ruled out by the coverage (at most 20%), both-sides and table checks. Two new unit tests cover three columns with 9 pt gutters, and a justified single column with no false gutter.

**Re-measured on all 20 PDFs:**

| Measure | 0.7.1 (held-out) | 0.8.0 |
|---|---:|---:|
| IRS Pub 17 p71 (3 columns) | 48.8% | **100%** |
| Correct page | 96.7% | **100%** |
| Mean completeness | 98.0% | **99.7%** |
| Order, single column | 100% | 100% |
| Order, multi-column | 92.3% | **100%** |
| Labels, false continues, validation | pass | pass |

No other document changed score. Like every earlier step, this was tuned on known pages; the next unseen PDFs are the next real test.
