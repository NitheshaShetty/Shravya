# ST-05: comparison against spec section 6 (task G1)

**2026-12-03.** PDF numbers are from CI run 47019279018 (artifact
`corpus-report`); DOCX and TXT from `corpus/results/docx-report.md` and
`txt-report.md`. How detection was tuned: `corpus/results/sections-tuning.md`.

## Corpus

| Kind | Needed | Have | Verdict |
|---|---|---|---|
| PDF with a usable outline | 6 | 9 (IRS ×3, LibreOffice guide, NASA handbook, NIST ×3, NASA slides) | PASS |
| PDF without one, with real headings | 5 | 5 ACL papers (hand lists, 135 sections) | PASS |
| PDF with no sections at all | 1 | 1 (the scanned NASA index) | PASS |
| DOCX with Heading 1 to 3 | 4 | 11 | PASS |
| DOCX without heading styles | 1 | 2 (Blood guidance, Word and LibreOffice) | PASS |
| TXT with chapter lines | 2 | 4 (Pride and Prejudice and Moby Dick, and a copy of each) | PASS |
| TXT without | 1 | 6 | PASS |
| Hindi | 1 (reported only) | 2 Hindi PDFs, 1 Hindi TXT: found counts reported | PASS |

- PDF outline lists come from qpdf (independent of PDFium), with the spec 4.2
  rules applied. DOCX lists come from the XML, TXT lists from the books' real
  chapter headings (any length), all drafted in Python.
- The 2 slide decks without an outline and the 2 Hindi PDFs have no expected
  list; their found counts are in the report.

## Thresholds

| Measure | Threshold | Result | Verdict |
|---|---|---|---|
| PDF with an outline: entries at levels 1 to 3 found, right level and start page | 100% | 100% (1,579 entries over 10 files) | PASS |
| DOCX: Heading 1 to 3 found, right level | 100% | 100% (617 headings over 14 files) | PASS |
| TXT: chapter lines found | 100% | 100% (392 over 10 files), after the G2 decision; 97.4% before (5 long Moby Dick titles) | PASS |
| PDF without an outline: recall | ≥ 90% | 91.9% | PASS |
| PDF without an outline: precision | ≥ 90% | 93.2% | PASS |
| Detected sections on the right start page | 100% | 100% after the expected list follows spec 5 for 2 NASA appendices whose target pages have no text (99.9% before) | PASS |
| Files with no sections reported as `hasSections: false` | 100% | 100% | PASS |
| Output passes ST-01 validation | 100% | 100% (PDF 18 of 18 latin files, DOCX 14, TXT 10) | PASS |
| Performance (4.7) | Met on the Nord | All earlier budgets met; PDF +2% to +7%, DOCX unchanged; TXT was +16% to +24%, fixed and checked on the PC (+0.4%; your decision: no second phone run) | PASS |

## Misses and limits

1. **TXT: 5 long chapter titles in Moby Dick (fixed).** Spec 4.5 limited a
   chapter line to 8 words; these titles have 9 to 16 words. Decided
   2026-12-03 (G2): the limit is now 20 words. Now 135 of 135. A Roman
   numeral of 7 letters ("XXXVIII") was also missed, and is fixed.
2. **PDF: two headings side by side.** In the ACL papers, a heading in each
   column on the same line can come out as one block ("4.1 Unsupervised STS
   4.2 Supervised STS"). This is ST-02's block layout. Recall still passes.
3. **Linux and macOS can differ on sections** in a PDF that does not embed
   its fonts: each system substitutes its own, and lines can group into
   blocks differently. Seen on 1 slide deck, 1 heading. Text is still gated
   identical; section differences are reported in the CI `compare` job.

## Decision (G2, 2026-12-03)

**Raise the TXT chapter-line limit from 8 to 20 words** (spec 4.5 updated).
Every threshold in section 6 now passes. The two limits above (side-by-side
PDF headings, Linux and macOS sections on PDFs without embedded fonts) are
recorded, not thresholds.
