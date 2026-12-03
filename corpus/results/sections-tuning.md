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

## 2026-12-03: second and third CI runs

Hand lists for the 5 ACL papers written from poppler's text (133 sections,
then 135: "Broader Impact" and "Limitation" were missed at first).

Seen (CI run 47014539005):
- **Outlines:** 97.4% found. NASA was a matching fault (a BEL character in
  qpdf's titles), now 100%. IRS Publication 334: all 118 titles are found,
  but on some pages the reading order differs from the outline's order (a
  chapter's "Introduction" read before its chapter heading).
- **Detection on the papers:** recall 89.5%, precision 54.3%. False headings:
  bold run-in leads ("Soft-removal function. During training, if to"), the
  paper title and author lines, table and figure text ("SST QQP QNLI",
  "Bidirectional Encoder"), and "Abstract" at level 2 or 3.

Changes:
1. A block whose next block on the page starts in lower case is a
   paragraph's first line, not a heading; so is a block with a sentence end
   inside ("Predictors. The CPs").
2. Front matter: on the first page with headings, headings before the first
   numbered or named heading are the title and authors, not sections.
3. A document with 3 or more numbered headings "numbers its headings": an
   unnumbered heading then must be the size of a numbered one, or a usual
   named heading (Abstract, References, Acknowledgements, Limitations, Ethics
   Statement, Broader Impact, Appendix, Conclusion…).
4. Named headings are level 1.
5. Scoring: where pages are known, order within one page is not scored.

## 2026-12-03: round 3

Seen (CI run 47017955359): precision 54.3% to 82.1%, but recall 89.5% to
85.2%. Outlines 99.4% (IRS 334 now 95.8%). The "next block starts in lower
case" rule also removed real numbered headings ("4.3 Results", "6 Ablation
Study": in reading order the other column came next), and appendix numbers
"A.2", "B.1" were not seen as numbering.

Changes:
1. Appendix numbering "A.2", "B.1.3" counts as numbering (a lone "A Title"
   does not: "A" is also a word).
2. Numbered and named headings are exempt from the paragraph-first-line rule.
3. An unnumbered block is not a heading when it starts in lower case, ends
   with a joining word ("and", "of", "the"…), has 2 or more commas, or comes
   straight after a numbered heading of the same size and weight (that
   heading's wrapped second line, "Similarity").

## 2026-12-03: round 4

Seen (CI run 47018711126): detection recall 91.9% (PASS), precision 85.5%.
Outlines 99.4%: in the IRS publications a chapter's "Introduction" can come
before the chapter heading in reading order, and the "no skipped level" rule
then changed its level.

Changes:
1. Outline marks keep their exact level (spec 4.2: an entry's level is its
   depth). The "no skipped level" rule stays for detected headings only.
2. In a document that numbers its headings, an unnumbered, unnamed heading
   must have 2 to 10 words, fewer than 2 words with digits, and must not end
   with "?" (run-in sentences, table labels, table header rows and checklist
   questions were the remaining false headings).
