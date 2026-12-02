# ST-03 status (handoff, 2026-12-01)

Spec, plan and tasks are approved. Read `tasks.md` for the ticked state and dated notes, and `corpus/results/docx-tuning.md` for what was learned about Word files.

## Done

- **A:** shared code split into `packages/shravya_extract_core`. ST-02 output is byte-for-byte unchanged. The iOS bench build has not got a CI runner yet, so re-run `bench-ios` by hand.
- **B to E:** DOCX extractor in `packages/shravya_extract_docx`, with 119 tests passing locally and in CI (Linux, Windows; macOS in the combined job).
- **F1:** 10 Word-saved GOV.UK files (Open Government Licence) in `corpus/docx`, recorded in `SOURCES.md`.
- **F3:** 2 LibreOffice-saved files, made in CI by the `docx-libreoffice` workflow.
- **F4 and F6:** draft tool and corpus report (`tool/draft_ground_truth.dart`, `tool/corpus_report.dart`). The report is in `corpus/results/docx-report.md`.
- **H1:** estimate tuned. Mean error went from 16% to 10%; 4 of 9 files are within 10% of Word's page count (spec target 80%).

## Decisions taken with the user (recorded in spec and plan)

- Q1 to Q6 as proposed: tables read row by row; no footnotes; list numbers spoken; headings marked from styles; Word's last layout used; image-only files flagged `likelyScanned`.
- A table row that Word split over pages is split at the same place (one `tableRow` per page). In the estimate, rows stay whole.
- Spec 6 (option 3): Word-layout pages are gated on the page total being within 2% of Word's saved count. Passage pages are gated once checked in Word for the web. Pages drafted from the file are reported only.

## Open: what to do next

1. **F2, Google Docs exports. Waiting on the user.** The two files `corpus/docx/google-docs-*.docx` currently in the folder (not committed) are byte-identical to the originals. Drive returned the uploaded Word file because it was in Office editing mode. The user needs to use **File → Save as Google Docs**, then **File → Download → Microsoft Word** from the new copy, and overwrite the two files. Then: check that the producer is no longer Word, run the report, add them to `SOURCES.md` (source: the matching GOV.UK file, Open Government Licence), draft and check the ground truth, and tick F2.
2. **F5, Word for the web page check. Waiting on the user.** The checklist is `corpus/docx/word-web-checklist.md` (7 files, 17 phrases, plus the totals). The pages Claude's extractor gives are in the session scratchpad only. When the numbers come back, add those passages to `corpus/docx/ground-truth/<file>.json` with `checkedInWord: true` and rerun the report.
3. **G, phone benchmarks. Done 2026-12-02.** Nord: every budget met (worst first chunk 0.37 s, 120 pages 0.30 s, memory +9.7 MB). Pixel skipped (user's decision). See `corpus/results/performance.md`.
4. **H2 and H3.** Compare against spec 6, then the user decides. Misses to put to them:
   - Word-layout totals: MMR 28 against 20 (its own marks contradict its page count), ASOEM 13 against 14.
   - Estimate: 4 of 9 files within 10%.
5. **I.** I1 (READMEs) done 2026-12-02. Left: I2 full CI run, I3 verification against spec 8, I4 close out.

Also done 2026-12-02: B2 and B4 in CI (`docx-fixtures` workflow), and a draft of H2 in `spec6-comparison.md` with the F2 and F5 rows pending.
