# ST-03: comparison against spec section 6 (task H2)

**2026-12-02.** All inputs are in (F2 and F5), and you decided (H3, at the
end). Numbers are from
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
| Word's layout, total within 2% of Word's saved count | all plausible files | 5 of 6 | **MISS (accepted):** ASOEM 13 against 14. MMR is now estimated (see miss 1) |
| Word's layout, passage on Word for the web's page | 100% of checked | 4 of 15 (27%) | **MISS (accepted):** now reported only |
| Estimated, passage within ±1 page of Word's page | ≥ 80% | 10 of 18 (56%) | **MISS (accepted):** now reported only |
| Estimated total within 10% of Word's | ≥ 80% of files | 3 of 7 (43%) | **MISS (accepted)** |
| Passes ST-01 validation | 100% | 14 of 14 | PASS |
| Performance budgets on the Nord | met | first chunk 0.37 s, 120 pages 0.30 s, +9.7 MB | PASS |

## The misses, with what is known

1. **MMR, Word's layout gives 28 pages, Word saved 20.** The file has 38
   layout marks for a 20-page count, so its own marks contradict its page
   count. Long table rows run over pages and are padded with empty
   paragraphs. F5 settled it: Word for the web also shows 20 pages, so the
   marks are wrong and the saved count is right. **Fixed (H3):** such files
   are now estimated, giving 23.
2. **ASOEM, 13 against 14.** One page short. Its layout marks are incomplete
   (8 marks for 14 pages) and it has 3 sections and text boxes.
3. **Estimate within 10% on 3 of 7 files.** Mean error is 10% (it was 16%
   before tuning, H1). Files with big tables and forms are the worst (MMR
   +15%, ASOEM -14%, dgsa +13%, LA -12%). The long text-heavy files are
   within 3%.
4. **No tracked-changes file and no Indic file** in the corpus (see above).
5. **Passage pages (F5).** See the next section. The biggest cause is that
   Word for the web lays pages out differently from desktop Word.

What this means for listening: pages in a DOCX are a guide for finding your
place, shown as approximate. A wrong page number never loses or reorders
text; text and order pass at 100%.

## Word for the web check (F5)

You checked 18 phrases in 7 files. "Saved" is desktop Word's page count in the
file. "Auto" uses Word's layout marks where the file has them; "Estimate"
ignores them.

| File | Saved | Web total | Our total | Phrase | Web page | Auto | Estimate |
|---|---:|---:|---:|---|---:|---:|---:|
| DfE template | 10 | 11 | 10 | "If you're copying and pasting" | 3 | 4 | 4 |
| | | | | "Headings are signposts" | 4 | 5 | 5 |
| | | | | "Label every column and row" | 7 | 8 | 8 |
| ASOEM | 14 | 14 | 13 | "The Aviation Safe Operating Environment Manual" | 1 | 2 | 2 |
| dgsa | 16 | 16 | 16 | "Please provide a brief summary" | 3 | **3** | 3 |
| | | | | "Is there any maintenance" | 9 | **9** | 8 |
| | | | | "Signature of responsible person" | 13 | **13** | 14 |
| LA toolkit | 42 | **55** | 42 | "All funding and development" | 12 | 9 | 8 |
| | | | | "Trained officers provide" | 33 | 22 | 22 |
| MMR | 20 | 20 | 28 | "Clinical condition or situation" | 7 | 6 | 7 |
| | | | | "the Green Book" | 7 | 6 | 7 |
| | | | | "routine varicella (MMRV)" | 17 | 26 | 21 |
| Climate Change | 166 | 161 | 165 | "both cases, 12 months" | 33 | 32 | 31 |
| | | | | "When an Operator has made a notification" | 82 | **82** | 81 |
| | | | | "1,500 MWh of delivered" | 132 | 135 | 134 |
| Work capability | 195 | 200 | 191 | "When a person is called to assessment" | 40 | 37 | 37 |
| | | | | "In Sb and Sc" | 100 | 93 | 95 |
| | | | | "The claimant is suffering" | 159 | 151 | 151 |

What this shows:

- **Word for the web is a different layout from desktop Word.** On 4 of 7
  files its total differs from desktop Word's own saved count: 11 against 10,
  55 against 42, 161 against 166, 200 against 195. So the reference itself
  moves by up to 31%, and a page-exact gate against it cannot be met by any
  method that follows desktop Word.
- **Where the two Words agree on the total** (dgsa, ASOEM, MMR), Word's marks
  put all 3 dgsa phrases on the exact page. ASOEM is one page early. MMR's
  marks are wrong (see miss 1).
- **Our pages are close in proportion.** Scaled to Word for the web's total,
  most auto pages land within 1 to 3 pages (for example the handbook: 37, 93
  and 151 of 191 become 39, 97 and 158 of 200, against 40, 100 and 159).
- **The report's page check was too loose and is fixed.** It scored a passage
  as on a page when its letters appeared in order anywhere on that page,
  which almost any full page satisfies. It now looks for the passage's own
  text. The drafted-page figure fell from 59% to 29% for the same reason.
  ST-02's PDF report uses the same loose check (a follow-up; PDF pages come
  from the file itself, so its results are less exposed).

## Decision (H3, 2026-12-02)

**Accept the misses, with one fix.**

- Passage pages checked in Word for the web are reported, not gated: that
  layout is not desktop Word's (spec 6 amended).
- The other misses are accepted. DOCX pages stay approximate. Text and order
  pass at 100%, and a wrong page never loses or reorders text.
- Fix: when Word's marks give a page total more than 10% and more than 1
  page away from Word's saved count, the file is estimated instead (plan
  4.4). This is checked only up to 300 saved pages, because it lays the file
  out twice. MMR goes from 28 pages to 23 (Word: 20). On the PC the first
  chunk of the 195-page handbook goes from 0.22 s to 0.70 s; the budget is
  2 s on the Nord.
