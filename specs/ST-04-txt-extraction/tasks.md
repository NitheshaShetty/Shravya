# ST-04 · TXT extraction with virtual pages: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-02) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-02) |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group with the message prefix `ST-04:`. **Ask before pushing** (rule for ST-04 onwards).

Package shorthand:
- `core/` means `packages/shravya_extract_core/`.
- `docx/` means `packages/shravya_extract_docx/`.
- `txt/` means `packages/shravya_extract_txt/`.

**(you)** marks steps that need you: a phone, or a judgement call.

---

## A. Shared sentence-end rule (the gate)

DOCX must behave exactly as before. No TXT code lands until A3 passes.

- [x] **A1. `core/lib/src/text/sentences.dart`.** `sentenceEnds(String text)` returns the positions where a sentence ends: `.`, `!`, `?` or `।`, then any closing quotes or brackets, then whitespace or the end of the text (plan 4.5). Exported from `shravya_extract_core.dart`.
  - **Check:** unit tests for each mark, closing quotes and brackets, the end of the text, and no end inside `3.5` or `e.g.x`.
  - **Done 2026-12-02:** `sentenceEnds` in core, with ST-03's abbreviation rule (e.g., Dr., initials) kept. 4 tests.
- [x] **A2. DOCX uses it.** Replace the private `_sentenceEnd` regex in `docx/lib/src/paginator.dart` with `sentenceEnds`.
  - **Check:** `docxExtractorVersion` stays 0.1.1.
  - **Done 2026-12-02:** `splitPoint` in the DOCX paginator calls it.
- [x] **A3. Gate: DOCX is unchanged.**
  - **Check:**
    - All 122 `docx/` tests and the `core/` tests pass locally.
    - The DOCX corpus report is identical to the last one, apart from the timing column.
  - **Done 2026-12-02:** core 40 tests, DOCX 122 tests pass; DOCX corpus report identical apart from timings.

## B. Package, test builder and decoders

- [x] **B1. Create `txt/`.** A pure-Dart package, SDK `^3.14.0`, depending on `shravya_extract_core` and `shravya_contracts` (paths) and `meta`. A `TxtExtractor implements Extractor` stub that throws `extract.internal`.
  - Add the error codes to `ExtractionErrors` in `core/`: `txt.encoding`, `txt.unsupported`, `txt.tooLarge`.
  - CI: a `txt` job (format, analyze, test) on Linux and **Windows** in `extract.yml`; add `packages/shravya_extract_txt/**` and `corpus/txt/**` to its path filters.
  - **Check:** the no-network job covers `txt/` (it checks every `packages/shravya_extract*`); CI green.
  - **Done 2026-12-02:** package, stub, the 3 error codes in core, a `txt` CI job on Linux and Windows, TXT tests added to the `macos` job, path filters. CI runs on the next push.
- [x] **B2. Test builder** `txt/test/support/txt_builder.dart`: writes a string as UTF-8 (with or without a BOM), UTF-16 LE or BE (with or without a BOM) or Windows-1252, with `\n`, `\r\n` or `\r` line endings.
  - **Check:** a test for each encoding against bytes written out by hand (for example `é` is `C3 A9` in UTF-8 and `E9` in Windows-1252).
  - **Done 2026-12-02:** `txtBytes(text, encoding:, bom:, newline:)`.
- [x] **B3. Decoders** `txt/lib/src/decoders.dart`: chunked UTF-16 LE and BE, and Windows-1252 (`latin1` plus the 32-entry table for `80` to `9F`).
  - **Check:** every string in the tests decodes the same whichever byte the 64 KB piece boundary falls on, including a split inside a surrogate pair (an emoji) and inside a UTF-8 Devanagari character.
  - **Done 2026-12-02:** `ChunkDecoder` for UTF-8 (Dart's chunked decoder), UTF-16 LE/BE (keeps a split byte and a split surrogate pair) and Windows-1252. Every sample decodes the same at every split position. The encoding is a `TxtEncoding` enum plus a separate "had a BOM" flag, rather than the plan's `utf8Bom` value.

## C. Pass 1: check the bytes (plan 4.1)

- [x] **C1. BOM and UTF-16 without a BOM.** `probe.dart` finds UTF-8, UTF-16 LE and UTF-16 BE BOMs, and the UTF-16 pattern in the first 4 KB (`00` or `09` high bytes in over 90% of pairs).
  - **Check:** tests for each BOM, English and Hindi UTF-16 without a BOM in both byte orders, and plain ASCII (which must stay UTF-8).
  - **Done 2026-12-02:** `Probe` in `probe.dart`. UTF-16 without a BOM also needs at least one `00` high byte, so ASCII full of tabs is not taken for UTF-16.
- [x] **C2. UTF-8 check, binary check, Windows-1252 fallback (Q1).** The UTF-8 state machine over the whole file; zero bytes and the control-character rate; Windows-1252 when UTF-8 fails and none of `81 8D 8F 90 9D` appear; otherwise `txt.encoding`.
  - **Check:** tests for valid UTF-8, overlong and surrogate sequences (invalid), a Windows-1252 file with `£`, `é` and curly quotes, a bad byte at 3 MB into a file, a PNG and a ZIP (binary), and invalid UTF-8 with `81` (`txt.encoding`).
  - **Done 2026-12-02:** "Many" control characters means more than 1 per 1,000 units plus 2, so a stray escape character in a short file is allowed.
- [x] **C3. Blank-line mode (Q2).** Count text lines and blank lines in the first 64 KB; blank-line mode at 1 blank per 40 text lines or more.
  - **Check:** tests for wrapped text with blank lines, no blank lines, 1 blank line in 100 lines (line mode), and blank lines holding spaces or tabs.
  - **Done 2026-12-02:** counted on bytes for 8-bit encodings and on code units for UTF-16; `
` counts once. 16 tests for group C.

## D. Pass 2: lines and paragraphs (plan 4.2, 4.3)

- [x] **D1. Decode and split lines.** Read the file in 64 KB pieces after the BOM, through the chosen decoder and `LineSplitter`; drop control characters other than tab and form feed; `cancel.checkpoint()` per piece.
  - **Check:** mixed `\r\n`, `\n` and `\r` in one file give the same lines; `\r\n` split across two pieces gives one line break.
  - **Done 2026-12-02:** `readLines` in `paragraphs.dart` (chunked decoder, then Dart's chunked `LineSplitter`). Tests read with pieces of 4 and 7 bytes.
- [x] **D2. Paragraphs.** Blank-line mode joins lines with a space until a blank line; line mode makes each line a paragraph; a form feed ends the paragraph and sends a "new page" mark (Q3). Text goes out line by line with a paragraph-end mark, never as a whole paragraph.
  - **Check:** tests for both modes, form feeds at the start, in the middle of a line and twice in a row, and indentation dropped.
  - **Done 2026-12-02:** `ParagraphReader` sends `LineText`, `ParagraphEnd` and `PageBreak` events. A stray U+FEFF is dropped too.

## E. Virtual paginator (plan 4.4)

- [x] **E1. Settings and the simple case.** `VirtualPageSettings(targetWords: 400, closeEnoughWords: 350, maxWords: 800)`. Whole paragraphs fill a page; a paragraph end at 350 words or more closes it.
  - **Check:** 100 paragraphs of 50 words make pages of 350 to 400 words, every break at a paragraph end.
  - **Done 2026-12-02:** `VirtualPaginator` in `virtual_paginator.dart`; holds only the current page's words.
- [x] **E2. Splitting a paragraph at the closest sentence end.** Look ahead up to `maxWords`; close at the sentence end closest to `targetWords`; `continues: true` on the cut block; the rest starts the next page.
  - **Check:** a 3,000-word paragraph gives about 8 pages, every break after a sentence end, `continues: true` on all parts but the last; a Hindi paragraph splits after `।`.
  - **Done 2026-12-02:** a place before the target is used only if it leaves at least half a page (200 words); a tie goes to the later place. A page that closes on a paragraph's last word before its end is seen gets `continues` cleared when the end arrives.
- [x] **E3. Line mode, forced breaks, form feeds, empty file.** In line mode, a line end closes a page only when it ends a sentence; 800 words with no sentence end break at the last line break or space; a form feed closes the page at once without creating empty pages; no words gives one page with `hasText: false`.
  - **Check:** a test for each, and a custom `targetWords: 100`.
  - **Done 2026-12-02:** forced breaks use the last line break past half a page, else the 800th word. 11 tests for group E.

## F. The extractor (plan 4.6, 4.7)

- [x] **F1. Orchestration and manifest.** Size check, pass 1, pass 2, `ChunkAssembler`, `pageKind: virtual`, labels null, title from the file name, language, totals, extractor `shravya-txt` 0.1.0. `TxtExtractionResult` with the encoding, the paragraph mode and dropped control characters.
  - **Check:** AC2 test: every fixture passes ST-01 validation with `pageKind: virtual`.
  - **Done 2026-12-02:** `TxtExtractor({clock, pages})` and `TxtExtractionResult` (encoding, `hadBom`, mode, dropped control characters). Tests for AC1 to AC5 and the empty file.
- [x] **F2. Errors and limits.** `txt.tooLarge` over `maxBytes` and at page `maxPages + 1`; `txt.unsupported`; `txt.encoding`; `extract.cancelled`.
  - **Check:** AC11: one test per error code.
  - **Done 2026-12-02:** 5 tests, each also checks the sink got `abort`.
- [x] **F3. Isolate, cancel, progress.** Runs in `IsolateExtractor`; progress with the byte-scaled estimate (plan 4.7).
  - **Check:** AC1 and AC10 tests: a generated 500,000-word file streams in 20-page chunks in order, progress reaches the end, and cancel stops within 1 s.
  - **Done 2026-12-02:** on a generated 500,000-word file: about 1,390 pages (its 60-word paragraphs close pages at 360 words, the 350-word rule), chunks in order, the progress estimate never below the pages done, cancel within 1 s in the isolate. `readLines` now waits for its callback after each piece, so chunks go out while the file is read.
- [x] **F4. Same output every time.**
  - **Check:** AC7 test: each fixture extracted twice gives byte-identical JSON.
  - **Done 2026-12-02:** manifest and chunks compared as JSON. 67 TXT tests in all.

## G. Corpus (spec 6)

- [x] **G1. Collect openly licensed TXT files** into `corpus/txt/`, recorded in `corpus/txt/SOURCES.md` with URL, licence, encoding and category. At least: 3 UTF-8 files, 2 of them 100,000 words or more (Project Gutenberg, authors who died before 1955); 2 hard-wrapped with blank lines; 1 one line per paragraph (for example GOV.UK text under the Open Government Licence); 1 Hindi (public domain).
  - **Check:** every licence allows redistribution and commercial use; Gutenberg's licence text inside each file is kept.
  - **2026-12-02:** 4 public-domain books from Gutenberg's official mirror (the main site refused automated downloads). Their Gutenberg marker lines were removed where the licence was not included. **Open:** the Hindi file.
  - **Done 2026-12-02:** Hindi added: Premchand's ईदगाह (Idgah) from Hindi Wikisource (public domain). Detected as `hi`.
- [x] **G2. Make the encoding variants** from corpus files with a script (Python codecs, in CI or locally): UTF-8 with a BOM, UTF-16 LE and BE, Windows-1252. Recorded in `SOURCES.md` as made from their source.
  - **Check:** 10 or more files in all, covering every row of the spec 6 table.
  - **Done 2026-12-02 (8 files so far):** `corpus/txt/make_variants.py`: Windows-1252 (from Pride and Prejudice), UTF-16 LE with a BOM and CRLF, UTF-16 BE without a BOM, and one line per paragraph. A Christmas Carol is a real UTF-8 file with a BOM and CRLF. `.gitattributes` marks `corpus/txt/*.txt` binary, so git keeps their bytes. **Open:** a Hindi file, and one more file to reach 10.
  - **Done 2026-12-02:** a CRLF copy of Moby Dick makes 10 files, covering every row of the spec 6 table.
- [x] **G3. Ground truth.** `txt/tool/draft_ground_truth.dart` drafts 3 passages per file at about 20%, 50% and 80%. A CI step decodes each file with Python (independent of our decoders) for the "every character" check.
  - **Check:** each passage checked by hand against the file in a text editor (by me; you can spot-check).
  - **Done 2026-12-02:** in Python (`corpus/txt/reference.py drafts`), not Dart, so the drafts and the reference text both come from Python's codecs. Each passage found word for word in its raw file, with its 2 paragraphs next to each other.
- [x] **G4. Corpus report** `txt/tool/corpus_report.dart` writes `corpus/results/txt-report.md`: encoding, text completeness, order, every character, page sizes and break kinds, same output, validation. A `txt-corpus` CI job runs it and uploads the report (reports only, never fails on thresholds).
  - **Check:** the report runs locally and in CI.
  - **Done 2026-12-02:** `txt/tool/corpus_report.dart --reference DIR`; CI job `txt-corpus` runs `reference.py text` first. All 8 files pass every spec 6 measure (pages in range 99.9%).

## H. Performance (spec 4.5)

- [x] **H1. Bench.** `txt/tool/make_bench_fixture.dart` writes a 500,000-word file. The bench app runs the TXT extractor too (`format: txt` in its report), on that file and the largest corpus book.
  - **Check:** the bench builds locally (`flutter build apk --release`) and in `bench-ios`.
  - **Done 2026-12-02:** the bench writes 2 TXT files on the phone (500,000 words, and 49 MB with `maxPages` raised to 30,000), and runs Moby Dick (`pg2701.txt`, copied into `assets/bench`, git-ignored). `flutter analyze` clean.
- [x] **H2. Nord run. (you)** Release APK by the pre-release route (or adb), then delete the release and its tag. Record the numbers in `corpus/results/performance.md`.
  - **Check:** first 20 pages ≤ 1 s, 500,000 words ≤ 10 s, peak memory ≤ 150 MB.
  - **Done 2026-12-02:** pre-release `bench-st04-h2`, deleted afterwards. 500,000 words: first chunk 0.12 s, total 2.06 s, +5.3 MB. Moby Dick: 0.10 s, 1.08 s. 49 MB (page limit raised): first chunk 1.39 s, total 41.5 s, +13.9 MB. `corpus/results/performance.md`.
- [x] **H3. Pass 1 on a 50 MB file.** Measure pass 1 alone on the Nord. If it passes 1 s, apply the fallback in plan risk 8. **(you)** decide if it is needed.
  - **2026-12-02, on the PC (compiled build):** pass 1 took 1.95 s for 48 MB, so its byte loop was rewritten (ASCII fast path, the UTF-8 check only on non-ASCII bytes, lines counted only in the first 64 KB): now 0.58 s. First chunk 1.06 s, of which the SHA-256 fingerprint is a separate full read. Such a file has about 26,000 pages and is refused with `txt.tooLarge` anyway; the largest file under 2,000 pages is about 5 MB. Waiting for the Nord numbers.
  - **Decided 2026-12-02 (you): accept, no fallback.** The first-chunk budget applies to files within the page limit, and all of them meet it. Recorded in spec 4.5.

## I. Compare and decide

- [x] **I1. Compare against spec 6**, every threshold, misses listed, in `spec6-comparison.md`.
  - **Done 2026-12-02:** `spec6-comparison.md`. Every measure passes. The only miss is the 49 MB file's first chunk, accepted in H3.
- [x] **I2. Decision. (you)** If everything is met, ST-04 is done. If not: tune, accept, or change the approach.
  - **Decided 2026-12-02 (you):** accept (see H3). ST-04 can close.

## J. Close out

- [x] **J1. READMEs.** Write `txt/README.md`; note TXT in `core/README.md`.
  - **Done 2026-12-02:** `txt/README.md`; TXT added to the core and bench READMEs.
- [x] **J2. Full CI run.** All green, including Windows and macOS.
  - **Done 2026-12-02:** `extract` run 46930564382 on commit `442136b`: every job green (Linux, Windows, macOS, `txt-corpus`, compare).
- [x] **J3. Verify against spec section 8**, criteria 1 to 11, with evidence, in `verification.md`.
  - **Done 2026-12-02:** all 11 met (criteria 8 and 9 with the H3 decision).
- [x] **J4. Close out.**
  - **Done 2026-12-02.**
  - Set ST-04 to **Done** in `docs/story.md` and in the spec, plan and tasks headers.
  - Comment on issue #8: PDF, DOCX and TXT extraction are done. The issue also covers section detection (ST-05), so it stays open until then.
  - Push (after asking).
