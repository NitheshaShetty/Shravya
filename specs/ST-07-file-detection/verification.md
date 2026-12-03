# ST-07: verification against spec section 8 (task H3)

**2026-12-03.** DOCX, TXT and core were checked on the PC. PDF was checked in
Linux-only CI runs:
[47075798715](https://github.com/NitheshaShetty/Shravya/actions/runs/47075798715)
and [47077555389](https://github.com/NitheshaShetty/Shravya/actions/runs/47077555389)
(`pdf-linux.yml`: tests, corpus report, fuzz), and
[47077562270](https://github.com/NitheshaShetty/Shravya/actions/runs/47077562270)
(`pdf-timing.yml`). Corpus numbers: `spec6-comparison.md`.

The full CI run [47080111233](https://github.com/NitheshaShetty/Shravya/actions/runs/47080111233)
(commit `bb0cf41`) passed every job: core, DOCX and TXT on Linux and
Windows, PDF tests and corpus on Linux, the DOCX and TXT corpus reports,
no-network, the combined macOS job, and `compare`.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Corrupted and password-protected PDF and Word files give a specific, understandable message | Codes: PDF `pdf.encrypted` (qpdf file, CI) and `pdf.corrupted` (broken-file tests); DOCX `docx.encrypted` (fixture) and `docx.corrupted` (11 broken-file cases); an old `.doc` gets `docx.legacyDoc`. Messages: `messages_test.dart` checks that every code has a key, a title and a plain sentence, with no jargon words. You approved the wording (`messages.md`, C2) | PASS |
| 2 | A document with no readable text is reported as empty | Tests: an empty Word file; empty and spaces-only text files; a blank PDF (3 empty pages, CI). All give `empty`. Core: `assess` rule tests | PASS |
| 3 | A mostly-picture PDF, or a picture-only Word file, is reported as scanned | Tests: a 5-page scanned PDF; scanned pages with printed page numbers (the numbers don't count as text); a Word file of pictures only. Corpus: the scanned NASA index gives `scanned`. Core: the 80% rule (79% stays readable), and the Word rule (19 words scanned, 20 readable) | PASS |
| 4 | Picture-only and blank pages are marked in the map | Map schema 1.1, `PageInfo.content`, with its own validation rule. PDF test: text, blank, drawing, two rules (blank), image inside a form, text. DOCX test: a picture-only page among text pages. TXT: empty files have a blank page. Core: marks follow roles changed while pending, and are right on both sides of a chunk edge | PASS |
| 5 | A PDF with only an owner password reads normally | qpdf-made test (empty open password, owner password, copying not allowed): reads both pages, `readable` (CI) | PASS |
| 6 | Every broken file and fuzz copy ends in success or a known code, within the time limit, with no crash and no `extract.internal` | Broken files: DOCX 11 of 11, TXT 7 of 7, PDF 7 of 7. Fuzz: 200 of 200 in each format. Three faults the fuzz check found were fixed, each with a test (DOCX file left open, TXT cut-off UTF-8, PDF unloadable page) | PASS |
| 7 | The existing corpus gives no false `empty`, `scanned` or `unreadableText` | Gated rows in the three corpus reports: DOCX 14 of 14 and TXT 10 of 10 `readable`; PDF 20 of 20 as expected | PASS |
| 8 | The performance budgets still hold, with at most 5% more time | DOCX −2.9% to +1.9%, TXT +3.4% and +3.9% (PC, compiled, median of 7, three rounds in turns). PDF +0.1% in total, each file −3.0% to +3.3% (one CI job). All earlier budgets were far from their limits, so they still hold. No phone run needed (nothing over 5%) | PASS |
| 9 | Every chunk passes ST-01 validation; PDF text stays identical between Linux and macOS | Validation is on in every test, broken-file test, fuzz copy and corpus report: all pass (the report's validation row PASS in all three formats). Linux against macOS: CI `compare` passed, text identical (run 47080111233) | PASS |

## Decisions recorded

- Very deep table nesting is read, not refused (spec 4.4 updated; G2).
- Text files with a few bad bytes keep the ST-04 rule, `txt.encoding` (G2).
