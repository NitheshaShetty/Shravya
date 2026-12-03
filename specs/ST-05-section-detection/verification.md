# ST-05 verification against spec section 8 (task H3)

**Done, 2026-12-03.** Criteria 1 to 10 are met. Final CI run (H2): `extract`
run 47026764714 on commit `f57f1e7`, every job green, including Windows and
macOS.

Extractors: `shravya-pdf 0.9.0`, `shravya-docx 0.2.0`, `shravya-txt 0.2.0`.
Tests: core 109, DOCX 126, TXT 71 (local and CI), PDF in CI (Linux and macOS).

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | PDF, DOCX and TXT maps carry sections as ST-01 4.4 defines, and pass ST-01 validation, including each block's `section` | **Met** | `SectionTracker` in `ChunkAssembler` (core tests "A2: SectionTracker", "sections through ChunkAssembler"). All three corpus reports run with validation on: PDF 18 of 18 latin files, DOCX 14 of 14, TXT 10 of 10. |
| 2 | A PDF with a usable outline gets one section per entry at levels 1 to 3, with the right start page | **Met** | PDF test "a usable outline gives sections at depth 1 to 3, on their pages"; corpus: 1,579 outline entries over 10 PDFs, 100% found at the right level and page. Core tests "D2: outline matching". |
| 3 | A PDF without one gets sections from heading-like lines; running headers, contents lines, captions and page numbers are never sections | **Met** | PDF tests "without an outline, headings are detected…", "a one-entry outline is not used; detection runs"; core group "D3: heading detection" (16 tests, including the tuning rules). Corpus, 5 papers: recall 91.9%, precision 93.2% (target 90% each). |
| 4 | DOCX Heading 1 to 3 become sections at levels 1 to 3; Title and Heading 4 to 9 do not | **Met** | DOCX group "ST-05: sections from Heading 1 to 3" (4 tests); corpus 100% (617 headings, 14 files). |
| 5 | TXT chapter lines become level-1 sections | **Met** | TXT group "ST-05: chapter lines become sections" (4 tests); core "A3: isChapterLine". Corpus 100% (392 chapter lines), after your G2 decision (limit 20 words). |
| 6 | Each section's start block is on its start page, and is a `heading` block where one matches | **Met** | ST-01 validation checks the start block sits on the start page (every test and report). Tests check `kind: heading` for DOCX headings, TXT chapter lines, PDF outline matches and detected headings. Corpus start pages 100%. |
| 7 | A document with no sections says so | **Met** | Tests "no heading styles: no sections" (DOCX), "no chapter lines: no sections" (TXT), "plain body text: no sections" (PDF). Corpus: every file without sections reports `hasSections: false`. |
| 8 | Sections are decided as chunks are sent: no block's section changes after its chunk has gone | **Met** | By design: marks are put on pending blocks, and `SectionTracker` stamps each block as it is sent (plan 4.1). Tests: "a section across a chunk boundary" (core), "sections over many pages and chunks" (DOCX, 45 sections over 3 chunks), the 25-page PDF detection test (learning spans the first chunk). |
| 9 | Corpus with expected section lists; section 6 thresholds met, or misses recorded and decided | **Met** | `corpus/sections/` (PDF outlines from qpdf, 5 papers by hand from poppler's text, DOCX from the XML, TXT from the books). `spec6-comparison.md`: every threshold passes after the G2 decision. Tuning: `corpus/results/sections-tuning.md`. |
| 10 | Performance budgets of ST-02 to ST-04 still hold on the Nord, and detection adds at most 10% | **Met** | Nord, 2026-12-03 (`corpus/results/performance.md`): every budget met; PDF +2% to +7%, DOCX unchanged. TXT was +16% to +24%; the chapter check was fixed and checked on the PC (+0.4%), which you decided is enough. |

## Notes

- **Known limits** (not thresholds; recorded in `spec6-comparison.md`):
  two PDF headings side by side in two columns can be one block (ST-02's
  layout); Linux and macOS can give different sections for a PDF that does
  not embed its fonts (1 heading on 1 slide deck). Text stays gated
  identical across systems; sections are reported in the CI `compare` job.
- **Spec changes during the story:** spec 4.5 (TXT chapter line up to 20
  words, G2). The plan moved outline matching and heading detection into the
  core package so they test without PDFium.
