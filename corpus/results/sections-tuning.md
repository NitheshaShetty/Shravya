# Section detection tuning (ST-05 task F1)

Changes are judged on the whole corpus, never on one file. Each entry says
what was seen, what changed, and what it did.

## 2026-12-02: first CI run (PDF extractor 0.9.0)

Seen in CI run 46934703461 (sections found per PDF, artifact `corpus-report`):

- **Outlines:** every outline PDF got sections. IRS Publication 334: 101
  sections against 118 outline entries (to be explained).
- **Detection, papers:** every numbered heading (1, 2, 2.1 …) was found. False
  headings came from figure and table text: diagram labels ("A _ C _ E",
  "B D", "<s> A B C D"), table header rows, and some bold lead-ins. The BART
  paper got 54 sections for about 30 real ones.
- **Levels:** "Abstract", "References" and appendices came out at level 3:
  the paper's title and figure text took the top size ranks.
- **Linux and macOS differed** on one slide deck ("1940 Research" a heading
  on Linux only): a size or weight right at a threshold.
- **Layout limit (ST-02):** two headings side by side in two columns can be
  one block ("4.1 Unsupervised STS 4.2 Supervised STS").

Changes:

1. **Sizes compared after rounding to half a point,** everywhere, so every
   PDFium build gives the same headings.
2. **Labels are not headings:** a heading needs a word of 3 or more letters,
   and at least half its words with 2 or more letters.
3. **Unnumbered headings take the level of numbered headings of the same
   size** ("Abstract" is the size of "1 Introduction", so level 1).

The DOCX and TXT expected lists also needed fixing while checking them
(a "TOC Heading" is not a section; headings inside tables and text boxes are
not sections), and title matching became stricter (short titles must be
equal). Results after these changes: next CI run.
