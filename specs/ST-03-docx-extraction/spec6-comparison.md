# ST-03: comparison against spec section 6 (task H2)

**Draft, 2026-12-02.** One input is still missing: the pages checked in Word
for the web (F5). The rows it changes are marked **pending**. Numbers are from
`corpus/results/docx-report.md` (14 committed files) and
`corpus/results/performance.md`.

## Corpus

| Kind | Needed | Have | Verdict |
|---|---|---|---|
| Real DOCX files | 12 | 14 (10 Word, 2 LibreOffice, 2 Google Docs) | PASS |
| Saved by Word, with Word's last page layout | 5, 2 of them 50+ pages | 8 with layout marks; 166 and 195 pages | PASS |
| Exported from Google Docs | 2 | 2 (DfE template, work capability handbook) | PASS |
| Saved by LibreOffice | 2 | 2 | PASS |
| With tables | 3 | 4 (Climate Change, dgsa, LA, MMR) | PASS |
| With numbered and bulleted lists | 3 | 5 (Blood, Climate Change, MMR, SCM, work capability) | PASS |
| With heading styles at 2 or more levels | 4 | 6 | PASS |
| With text boxes | 1 | 4 (ASOEM, DAM, SCM, DfE template) | PASS |
| With tracked changes | 1 | 0 | **MISS** |
| In Hindi or another Indic script | 1 (reported only) | 0 | **MISS** |

- **Tracked changes:** no openly licensed file found had any. The code path is
  covered by generated test files (inserted text kept, deleted text dropped).
- **Indic script:** none in the corpus. A generated test covers mixed English
  and Hindi. ST-02 had the same gap for PDF.
- **Google Docs files:** they carry no page count and no layout marks, so
  their pages are always estimated and not gated. The estimate gives 10 and
  195 pages; Word counts 10 and 195 for the same documents saved by Word.
  Text and order pass, and both pass ST-01 validation.

## Thresholds

| Measure | Threshold | Result | Verdict |
|---|---|---|---|
| Text completeness | ≥ 99% | 100.0% | PASS |
| Reading order on sample passages | 100% | 100.0% | PASS |
| Headings marked `heading`, right level | 100% | Generated tests (AC3), including a translated style ID. Not scored on the corpus. | PASS (tests) |
| Explicit page breaks respected | 100% | Generated tests (AC4). Not scored on the corpus. | PASS (tests) |
| Word's layout, total within 2% of Word's saved count | all plausible files | 5 of 7 | **MISS:** MMR 28 against 20, ASOEM 13 against 14 |
| Word's layout, passage on Word for the web's page | 100% of checked | not checked yet | **pending (F5)** |
| Estimated, passage within ±1 page of Word's page | ≥ 80% | not checked yet | **pending (F5)** |
| Estimated total within 10% of Word's | ≥ 80% of files | 3 of 7 (43%) | **MISS** |
| Passes ST-01 validation | 100% | 12 of 12 | PASS |
| Performance budgets on the Nord | met | first chunk 0.37 s, 120 pages 0.30 s, +9.7 MB | PASS |

## The misses, with what is known

1. **MMR, Word's layout gives 28 pages, Word saved 20.** The file has 38
   layout marks for a 20-page count, so its own marks contradict its page
   count. Long table rows run over pages and are padded with empty
   paragraphs. F5 will show which of the two is right.
2. **ASOEM, 13 against 14.** One page short. Its layout marks are incomplete
   (8 marks for 14 pages) and it has 3 sections and text boxes.
3. **Estimate within 10% on 3 of 7 files.** Mean error is 10% (it was 16%
   before tuning, H1). Files with big tables and forms are the worst (MMR
   +15%, ASOEM -14%, dgsa +13%, LA -12%). The long text-heavy files are
   within 3%.
4. **No tracked-changes file and no Indic file** in the corpus (see above).

What this means for listening: pages in a DOCX are a guide for finding your
place, shown as approximate. A wrong page number never loses or reorders
text; text and order pass at 100%.

## For the decision (H3)

The options from the tasks are: tune further, accept, or change the approach.
This is put to you after F2 and F5, when the pending rows are filled in.
