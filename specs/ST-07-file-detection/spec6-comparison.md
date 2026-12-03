# ST-07: comparison against spec section 6 (task G1)

**2026-12-03.** DOCX and TXT were checked on the PC. PDF was checked in CI,
Linux only, in run
[47075798715](https://github.com/NitheshaShetty/Shravya/actions/runs/47075798715)
(workflow `pdf-linux.yml`, commit `689a762`). The full CI run, macOS
included, comes at H2.

## Corpus

| Needed | Have | Verdict |
|---|---|---|
| Broken files, one set per format, all the cases in spec 4.4 | `brokenCopies` and `brokenDocxCopies` (core `testing/`): zero bytes, random bytes, cut at 10/50/90%, bytes changed in the middle, another format's bytes; for Word, also a ZIP that isn't Word, no main part, broken XML, tables nested 5,000 deep. PDF open password and owner password made with qpdf; the encrypted Word fixture; the existing zip-bomb test | PASS |
| The existing corpus as verdict files (the scanned NASA index `scanned`, the rest `readable`) | 20 PDFs, 14 DOCX, 10 TXT, each with a gated Verdict row in its report | PASS |
| Generated verdict files: blank PDF, picture-only PDF, text PDF with picture pages, picture-only Word, empty Word, empty and blank-only text | All present and passing. The whole-blank PDF test was added at G1 and passed in CI run 47077555389 | PASS |
| Fuzz: at least 200 damaged copies per format, from 3 corpus files each, fixed seed | 200 per format (seeds 701 DOCX, 702 TXT, 703 PDF), 3 files each; each failure prints seed and copy number | PASS |

## Thresholds

| Measure | Threshold | Result | Verdict |
|---|---|---|---|
| Broken files with the expected outcome | 100% | DOCX 11 of 11, TXT 7 of 7, PDF 7 of 7, plus the two qpdf PDFs (open password: protected; owner password only: reads) | PASS (see note 1) |
| Fuzz copies ending in success or a known code | 100%; no crash, hang or `extract.internal` | DOCX 200 (198 damaged, 2 read); TXT 200 (135 read, 64 `txt.encoding`, 1 not text); PDF 200 (143 read, 57 damaged) | PASS, after 3 fixes (note 2) |
| Time for any broken or fuzz file | ≤ 10 s on the PC, each | DOCX and TXT: every fuzz run of 200 copies took about 6 s in total. PDF: under 10 s each in CI (the runner kills a copy at 10 s); the 200 copies took 27 s | PASS (PDF measured in CI, as PDFium can't run on the PC) |
| Verdicts as expected on the verdict files | 100% | Corpus: 44 of 44. Generated files: all as expected | PASS |
| Corpus files wrongly called `empty`, `scanned` or `unreadableText` | 0 | 0 | PASS |
| Page marks as expected on the generated files | 100% | PDF: text, blank, drawing, 2 rules (blank), image inside a form, scanned pages with printed page numbers (picture-only). DOCX: a picture-only page among text pages. TXT: blank pages of empty files | PASS |
| Every error code and verdict has a message with key, title and text | 100% | All 14 codes (`extract.cancelled` has none, on purpose: the user stopped it) and all 4 verdicts; checked by `messages_test.dart` | PASS |
| Performance | Earlier budgets met; whole-document time up by at most 5% | DOCX −2.9% to +1.9%; TXT +3.4% and +3.9% (PC, compiled, median of 7, three rounds in turns, against `9fc5a81`). PDF +0.1% in total, each file −3.0% to +3.3% (CI, one job, versions in turns) | PASS |

## Notes

1. **Tables nested very deep** are read normally, in DOCX (5,000 levels in
   the test; 200,000 tried once, 5 s). Spec 4.4 expected "damaged or too
   large". The point of the rule, no crash and no running out of memory, is
   met, and the user can still listen to the file. The test expects
   `readable`.
2. **Faults the fuzz check found, all fixed, each with a test:**
   - DOCX: a damaged `[Content_Types].xml` left the file open after the
     error (4 of 200). On a phone, that leaks a file handle each time.
   - TXT: a UTF-8 file cut off inside its last character gave
     `txt.encoding` (41 of 66 cut-off Hindi copies). It now reads, without
     the partial character. A Windows-1252 file ending in `é` still reads as
     Windows-1252.
   - PDF: a page PDFium could not load made the whole file end as
     `extract.internal` (1 of 200). The page is now empty, and the other
     pages are read.
3. **Text files with a few bad bytes.** 64 of the 200 TXT fuzz copies end as
   `txt.encoding` ("Can't read the characters"). Most have random bytes
   changed in the middle. This follows the ST-04 rule (Q1): bytes that are
   neither UTF-8 nor plain Windows-1252 give `txt.encoding`. It is a known
   code, so it passes. Reading such a file with the bad bytes dropped would
   be kinder, but it changes an ST-04 decision. **For your decision (G2).**
4. **PDF picture check, small change from plan 4.3.** The plan checked only
   pages without body blocks. The check now counts objects in the loop the
   reader already ran on every page, so top-level objects cost nothing
   extra. Form objects are opened only while no picture has been found. The
   PDF timing will show whether this costs anything.
5. **CI use.** Two Linux-only runs (1 min 20 s and 2 min 9 s), started by
   hand with your go-ahead, after pushes with `[skip ci]`. No macOS minutes
   were used.

## PDF timing

CI run [47077562270](https://github.com/NitheshaShetty/Shravya/actions/runs/47077562270)
(`pdf-timing.yml`, refs `9fc5a81 HEAD`, one Linux job, three rounds in
turns, each the median of 7 runs), in milliseconds:

| File | Before ST-07 | Now |
|---|---:|---:|
| acl-n19-1423-bert | 175 | 179 (+2.3%) |
| fixture-120-pages | 349 | 349 (0.0%) |
| irs-p17-federal-income-tax | 2,984 | 2,894 (−3.0%) |
| libreoffice-7.4-getting-started | 2,356 | 2,330 (−1.1%) |
| nasa-systems-engineering-handbook | 1,994 | 2,046 (+2.6%) |
| usgs-mineral-commodity-summaries-2024 | 2,189 | 2,262 (+3.3%) |
| **Total** | 10,047 | 10,060 (+0.1%) |

The picture check (note 4) costs nothing measurable.

The same day, run
[47077555389](https://github.com/NitheshaShetty/Shravya/actions/runs/47077555389)
passed every PDF test (the blank-PDF test included), the corpus report and
the fuzz (200 of 200).

## What is left

Nothing for spec section 6: every measure passes.

## Decisions (G2, 2026-12-03)

- **Note 1, deep nesting:** accepted. Such files are read; spec 4.4 now says
  so.
- **Note 3, bad bytes in text files:** keep the ST-04 rule (`txt.encoding`).
  It can come back later as its own small story.
- **PDF performance:** timed in one Linux job: +0.1% in total. PASS.
- Everything in spec section 6 is met.
