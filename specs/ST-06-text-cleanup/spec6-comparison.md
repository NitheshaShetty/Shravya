# ST-06: comparison against spec section 6 (task G1)

**2026-12-03.** PDF numbers are from CI run 47056570974 (commit `ead9fec`,
job `corpus (ubuntu-latest)`). How cleanup was tuned:
`corpus/results/cleanup-tuning.md`.

## Corpus

| Needed | Have | Verdict |
|---|---|---|
| The PDF corpus (20 files; 32 checked pages) | The same 20 files and 32 pages | PASS |
| For each checked page: the expected role of each margin block | 56 headers, footers and page numbers in `corpus/cleanup/pdf/*.json` | PASS |
| For each checked page: every line-end hyphen and its expected result | 212 hyphens, from poppler's text (independent of PDFium) | PASS |
| Generated files for the edge cases | PDF fixtures: running header and page number, hyphens inside a block and over a page break, a bold repeating footer. Core tests: chapter-changing and alternating headers, one-off notes, short documents, footnote markers, numbered-title footers, References sections. TXT: page-number paragraphs | PASS |

- The expected roles began as our own draft, then were checked against
  poppler's text and the page images; 5 misses were added by hand.
- Text that our extractor does not have at all (the NASA handbook's footer)
  is not listed: it is never spoken.

## Thresholds

| Measure | Threshold | Result | Verdict |
|---|---|---|---|
| Headers, footers and page numbers found (recall) | ≥ 90% | 94.6% (53 of 56) | PASS |
| Flagged blocks that really are headers, footers or page numbers (precision) | ≥ 98% | 100% (53 of 53) | PASS |
| Body text wrongly flagged | ≤ 0.2% of body words | 0% (0 of 16,024) | PASS |
| Line-end hyphens joined as expected | ≥ 95% | 97.2% (206 of 212) | PASS |
| Text completeness, flagged blocks included | Unchanged from ST-02 (≥ 98%) | 99.7% mean, as before; correct page 100%; reading order 100% | PASS |
| Every chunk passes ST-01 validation | 100% | All 20 files extract with validation on (the report's gated count is the 18 Latin-script files; the 2 Hindi files are reported apart, as in ST-02) | PASS |
| Performance | Earlier budgets met; whole-document time up by at most 5% | DOCX and TXT within ±3.5%; PDF +3.5% in total; USGS +2.5% to +7.7% over three jobs | **Accepted** (your decision, 2026-12-03) |

## Performance

Measured as the same code run back to back on one machine, against the
version before ST-06 (`b9275de`), each figure the median of 7 runs.

| Format | Where | Result |
|---|---|---|
| DOCX (4 bench files) | PC, compiled | −3.5% to +2.7% |
| TXT (500,000 words, Moby Dick) | PC, compiled | −1.6%, −1.0% |
| PDF (6 bench files) | CI Linux runner, one job, 3 rounds in turns | +3.5% in total (run 47056583133): BERT +2.8%, fixture +4.5%, IRS p17 +1.7%, LibreOffice +3.7%, NASA +1.5%, **USGS +7.7%** |

USGS was timed in three separate jobs: +7.1%, +7.7% and +2.5%. A check of
each ST-06 step in one job (run 47058351791) found no single cause: −2.0%
after A (roles), −1.3% after C (margins), −0.3% after D2 (PDF wiring), +2.5%
now. The gap is mostly noise between runners, plus a small real cost. You
accepted this without more runs, since the GitHub Actions minutes for the
month were 90% used. The earlier budgets (first chunk, whole document) are
far from their limits, so they are still met.

PDF cannot run on this PC (no C++ toolchain), so it was timed in CI. Times
from separate CI jobs vary from −14% to +33% for the same code, so only a
same-job comparison is fair (`.github/workflows/pdf-timing.yml`).

## Misses

The 3 margin texts and 6 hyphens that are left are each explained in
`corpus/results/cleanup-tuning.md`:

- 2 slide headers and footers that are on too few slides to count as
  repeating, and 1 header on only a 2-page spread;
- 1 compound ("state-of-the-art") split at its own hyphen;
- 3 words whose halves are in different blocks;
- 2 words where the page's text order mixes two columns (an ST-02 point).
