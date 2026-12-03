# ST-06: verification against spec section 8 (task H3)

**2026-12-03.** CI run 47057793837 (commit `ec61cfa`) passed every job:
core, DOCX and TXT on Linux and Windows, PDF tests and corpus on Linux, the
combined macOS job, and `compare`. No code has changed since. Corpus
numbers: `spec6-comparison.md`.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Running headers and footers in PDFs get `header` / `footer`; one-off margin text stays `body` | Core tests (`margins_test.dart`): a header on every page, on all but the first, chapter-changing and alternating headers, numbered-title footers; a one-off note and a header on few pages of a long stretch stay body. PDF test: running header flagged on all 25 pages; a bold repeating footer is a footer. Corpus: 94.6% found, 100% of flagged blocks right | PASS |
| 2 | Standalone page numbers get `pageNumber` in PDF and TXT | Core: `isPageNumber` forms (12, xii, Page 3 of 10, - 4 -, पृष्ठ 5 and more); several lone numbers are footnote markers, not page numbers. PDF test: "Page n of 25" on every page. TXT test group "ST-06 D1: page-number lines" | PASS |
| 3 | Flagged blocks keep their text and stay in the map | Core test A1 (a flagged block keeps its text and role); PDF test: all 25 headers present, with their text. Completeness counts flagged blocks: 99.7%, as before | PASS |
| 4 | Line-end hyphens joined as in 4.4, also across a page break | Core tests: joinLines cases ("docu-ment", "non-English", "COVID-19", "e-mail", soft hyphen, PDFium's U+0002, spaces after the hyphen) and joinAcrossPages. PDF tests: inside a block, and over a page break (the rest of the word moves back). Corpus: 97.2% (206 of 212) | PASS |
| 5 | References sections get `reference` | Core test A2 (References, Bibliography, Works Cited, Literature Cited, with or without numbering; up to the next section at the same or a higher level). DOCX test: a References section marks its text as reference | PASS |
| 6 | Roles decided before a chunk is sent; a flagged block never starts a section | Roles are set on pending blocks only (`ChunkAssembler`); the PDF classifies each chunk just before the next one starts. Core test A1: a flagged block starts no section. PDF tests: running headers start no section; a detected heading that is a repeating footer loses its mark (F1) | PASS |
| 7 | Corpus thresholds met, or misses recorded and decided | All four met (recall 94.6%, precision 100%, body words wrongly flagged 0%, hyphens 97.2%); the 9 misses that are left are explained in `corpus/results/cleanup-tuning.md` | PASS |
| 8 | Performance budgets hold on the Nord, with at most 5% more time | **Not run on the Nord.** Same-machine checks instead: DOCX and TXT on the PC −3.5% to +2.7%; PDF in one CI job +3.5% in total, USGS +2.5% to +7.7% over three jobs, no single step to blame. You accepted this with no phone run (2026-12-03), with the Actions minutes for the month 90% used | ACCEPTED |
| 9 | Every chunk passes ST-01 validation; PDF text identical on Linux and macOS | Validation on in every test and corpus report (all 20 PDFs ok). CI `compare` passed: text identical between Linux and macOS | PASS |
