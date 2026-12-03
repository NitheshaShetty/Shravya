# Cleanup tuning (ST-06, task F1)

The checked set: 32 PDF pages, with 56 headers, footers and page numbers and
212 line-end hyphens (`corpus/cleanup/pdf`). The scores come from the PDF
corpus report, part "Cleanup (ST-06)".

## Round 1 (commit d55ad12)

| Measure | Result | Threshold |
|---|---|---|
| Headers, footers and page numbers found | 91.1% (51 of 56) | ≥ 90% |
| Flagged blocks that are expected | 100.0% (51 of 51) | ≥ 98% |
| Body words wrongly flagged | 0.0% (0 of 16,029) | ≤ 0.2% |
| Line-end hyphens joined | 97.2% (206 of 212) | ≥ 95% |

All four passed on the first run. Five margin texts and six hyphens were
missed.

## Round 2 (commit c47b532): slide footers

The cause: on the GRC slides (no outline), the footers "Glenn Research
Center" and "Aeronautics Directorate" are bold and large. Heading detection
took them for headings. Blocks with a section mark skipped the role pass, so
they stayed body, and they also gave 25 false sections.

The change: when detection marked a block, but the margin pass finds it is
a repeating footer or a page number, the footer wins. The mark is dropped and
the block is a paragraph again. This applies to footers only. A header can
share its text with a chapter title on the chapter's first page, so headers
keep the mark. Outline marks are never dropped. New test: "a bold repeating
footer is a footer, not a section".

| Measure | Result |
|---|---|
| Headers, footers and page numbers found | **94.6% (53 of 56)** |
| Flagged blocks that are expected | 100.0% (53 of 53) |
| Body words wrongly flagged | 0.0% (0 of 16,024) |
| Line-end hyphens joined | 97.2% (206 of 212) |

ST-05 is unchanged: detection recall is 91.9% and precision 93.2%. The GRC
deck has 125 detected sections instead of 150. Correct page stays at 100%,
and completeness at 99.7%.

## The misses that are left (understood, not fixed)

Margin texts (3):

- **Four transformations slides, page 21.** The header "National
  Aeronautics and Space Administration" is on 3 of 42 slides, and
  "www.nasa.gov" on 11 of 42, scattered among the title slides. That's less
  than half of the stretch, so the repeat rule (spec: at least 3 pages and at
  least half of the stretch) does not apply. Lowering the share would flag
  real one-off lines on other files. It's a short line, read once per slide.
- **USGS page 173, "STONE (DIMENSION)".** Each commodity has a 2-page
  spread with its own header, so each header is on 2 pages only, below the
  3-page minimum. This header is also that commodity's section title, so
  reading it out does no harm.

Hyphens (6):

- **"stateof" (Sentence-BERT p2).** The real word is "state-of-the-art",
  split after "state-of". We give "stateof-the-art". A hyphen at a line end
  that was part of the word cannot be told apart from a split hyphen. Rare;
  it's listed as a known limit.
- **"architectures", "questions" (BERT p3), "surrender" (IRS p71).** The
  two halves are in different blocks (a column or box break between them).
  Joining happens inside a block and across a page break, not between
  blocks on the same page. A join between blocks would risk joining words
  from different columns when the order is wrong.
- **"evaluating", "engagement" (NIST p38).** The page's text order mixes two
  columns ("engage-" is followed by a line from the other column). This is
  a layout order point from ST-02, not a cleanup fault.

Nothing more is planned for F1. The misses are for the user's decision in
G2.
