# ST-04 verification against spec section 8 (task J3)

**Done, 2026-12-02.** Criteria 1 to 11 are met. Final CI run (J2): `extract`
run 46930564382 on commit `4907f2c`, every job green, including Windows and
macOS.

Extractor `shravya-txt 0.1.0`, 67 tests. Test names are from
`packages/shravya_extract_txt/test/`.

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | Implements the shared `Extractor` interface unchanged, runs in `IsolateExtractor` | **Met** | `TxtExtractor implements Extractor`. Only new error codes and the shared `sentenceEnds` were added to the core; DOCX output stayed the same (task A). Tests "AC1, AC2: implements the interface; valid map, virtual pages" and "runs in the background isolate, and cancels within 1 s". The bench runs it in `IsolateExtractor` on the Nord. |
| 2 | Maps pass ST-01 validation for every corpus file, `pageKind: virtual` | **Met** | Corpus report with validation on: 10 of 10 (`corpus/results/txt-report.md`). Every test runs with validation too. |
| 3 | UTF-8 (with and without a BOM) and UTF-16 (both byte orders, with and without a BOM) decoded correctly; unreadable bytes give `txt.encoding` | **Met** | Tests "AC3: every encoding gives the same blocks", "AC3: Hindi in UTF-8 and UTF-16", the C1 group (BOMs, UTF-16 without a BOM) and the B3 decoder tests (every split position). Corpus: encoding found right on 10 of 10, and every character matches Python's own reading. "AC11: every error code txt.encoding". |
| 4 | Paragraphs split on blank lines; a file without blank lines gives one paragraph per line | **Met** | Test "AC4: blank lines, or one paragraph per line", the C3 and D2 groups. Corpus: `lines-pg1952.txt` in line mode. |
| 5 | About 400 words a page (a setting), breaking only at sentence ends, except the no-punctuation case | **Met** | Tests "AC5, AC6: about 400 words a page, split at sentence ends", "AC5: the page size is a setting", the E groups. Corpus: 99.8% of pages hold 300 to 500 words, and every break is at a sentence or paragraph end. |
| 6 | A paragraph split over pages has `continues: true` on every part but the last | **Met** | Tests "AC5, AC6: …" and "one 3,000-word paragraph"; "a paragraph ending on the target exactly does not continue". |
| 7 | The same file and setting always give the same output | **Met** | Test "AC7: the same file gives the same output". Corpus: every file run twice, 10 of 10 identical. |
| 8 | Corpus with ground truth; section 6 thresholds met, or misses recorded and decided | **Met** | 10 files, 3 passages each (`corpus/txt/ground-truth/`). Every section 6 measure passes (`spec6-comparison.md`). The one performance miss, on a file the page limit refuses anyway, was accepted on 2026-12-02 (H3). |
| 9 | Performance budgets met on the Nord with a release build | **Met (with the H3 decision)** | 500,000 words: first chunk 0.12 s, total 2.06 s, +5.3 MB. A 49 MB file (timed with the page limit raised): first chunk 1.39 s, accepted (spec 4.5). `corpus/results/performance.md`. |
| 10 | Cancel within 1 s, progress reported, no network calls, pure Dart | **Met** | Tests "runs in the background isolate, and cancels within 1 s", "500,000 words: chunks of 20 in order, progress to the end", "extract.cancelled before the first page". The CI no-network job covers every `packages/shravya_extract*`. The `txt` CI job runs on Windows and Linux. The package uses only `dart:` libraries and our own packages. |
| 11 | Each section 7 error comes from at least one test | **Met** | Group "AC11: every error code": `txt.encoding`, `txt.unsupported` (a PNG renamed to `.txt`), `txt.tooLarge` (over the byte limit, and over the page limit), `extract.cancelled`. |

## Notes

- **The Hindi corpus file** may still be protected in the US until the end
  of 2028 (`corpus/txt/SOURCES.md`). It is public domain in India and the
  UK. It is test data only.
- **Pass 1 was made 3 times faster** during task H (0.58 s for 48 MB on the
  PC, from 1.95 s), with no change in output.
