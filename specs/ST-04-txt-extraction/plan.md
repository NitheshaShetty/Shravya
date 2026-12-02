# ST-04 · TXT extraction with virtual pages: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-02 |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |
| **Next** | [tasks.md](tasks.md) |

## 1. Approach in one paragraph

The file is read twice, both times in 64 KB pieces, never whole. **Pass 1 (check)** is a fast scan of the bytes with no text built: it finds the encoding (BOM, UTF-16 pattern, valid UTF-8, or Windows-1252), spots binary files, and decides whether the file uses blank lines between paragraphs. **Pass 2 (read)** decodes the pieces with the chosen decoder, splits them into lines, joins lines into paragraphs, and feeds the text to a **virtual paginator**. The paginator keeps only the current page in memory and closes a page at about 400 words, at a sentence end. Pages go to the shared `ChunkAssembler` and the sink exactly as in ST-02 and ST-03. The code is pure Dart, in a new package that depends only on `shravya_extract_core`.

## 2. Library choice

| Need | Option | Verdict |
|---|---|---|
| UTF-8 | `dart:convert` `utf8.decoder`, chunked conversion (handles a character split between two pieces) | **Chosen** |
| UTF-16 LE and BE | `dart:convert` has no UTF-16 decoder. Pairs of bytes to code units, then `String.fromCharCodes` (which joins surrogate pairs). About 30 lines | **Write it** |
| Windows-1252 | `dart:convert` `latin1` is ISO-8859-1, which differs in bytes 0x80 to 0x9F (`€`, `‘`, `’`, `“`, `”`, `–`, `—` and others). A 32-entry table on top of `latin1` | **Write it** |
| `charset` or `enough_convert` packages | Many encodings, but more than we need, and one more dependency | Rejected |
| Line splitting | `dart:convert` `LineSplitter`, chunked (handles `\r\n` split between pieces) | **Chosen** |

So **no new dependency**. Only `dart:` libraries and our own packages.

## 3. Package layout

```
packages/shravya_extract_core/
  lib/src/text/sentences.dart          NEW: the sentence-end rule, moved from the DOCX paginator (4.5)

packages/shravya_extract_docx/
  lib/src/paginator.dart               uses the shared rule; output unchanged

packages/shravya_extract_txt/          NEW, pure Dart; depends on shravya_extract_core, shravya_contracts, meta
  lib/shravya_extract_txt.dart
  lib/src/
    txt_extractor.dart                 orchestration: size check, pass 1, pass 2, chunks, manifest, errors
    probe.dart                         pass 1: encoding, binary check, blank-line mode (4.1, 4.2)
    decoders.dart                      chunked UTF-16 LE/BE and Windows-1252 decoders
    paragraphs.dart                    lines to paragraph text, form feeds, blank-line and line modes (4.3)
    virtual_paginator.dart             paragraph text to pages of about 400 words (4.4)
  test/
    support/txt_builder.dart           writes test files in any encoding
  tool/corpus_report.dart              TXT quality report (spec 6)
  tool/draft_ground_truth.dart         drafts sample passages (6)
  tool/make_bench_fixture.dart         writes the 500,000-word bench file

corpus/txt/                            committed open-licence TXT files
  SOURCES.md
  ground-truth/<file>.json
corpus/results/txt-report.md           generated
```

## 4. Key design

### 4.1 Pass 1: check the bytes (spec 4.1, Q1)

One scan over the file in 64 KB pieces, counting as it goes. No strings are built.

1. **BOM:** `EF BB BF` is UTF-8, `FF FE` is UTF-16 LE, `FE FF` is UTF-16 BE. A BOM decides the encoding, and the rest of the scan only counts lines.
2. **UTF-16 without a BOM,** from the first 4 KB. In UTF-16, the "high" byte of each pair takes very few values: `00` for Latin text, `09` for Devanagari. If over 90% of the bytes in even positions (or odd positions) are `00` or `09`, and almost none in the other position are, the file is UTF-16 with that byte order.
3. **UTF-8 check:** a small state machine checks every byte sequence is valid UTF-8 (no overlong forms, no surrogates). It stops at the first invalid sequence.
4. **Binary check:** a zero byte (outside UTF-16), or more than 1 control character per 1,000 bytes (other than tab, line feed, carriage return and form feed), means `txt.unsupported`.
5. **Windows-1252 (Q1):** if the UTF-8 check fails, the file is read as Windows-1252 when it passes the binary check and contains none of the 5 bytes Windows-1252 leaves undefined (`81`, `8D`, `8F`, `90`, `9D`). Otherwise `txt.encoding`.
6. **Blank-line mode (spec 4.2, Q2):** it counts text lines and blank lines in the first 64 KB. **Blank-line mode** when there is at least 1 blank line per 40 text lines. Otherwise **line mode**.

Why scan the whole file first: an invalid UTF-8 byte (a single `£` from Windows) can sit on page 300, after the first chunks have gone to the sink. Choosing the encoding up front means the output never changes halfway. The scan is cheap: about 50 MB a second or more on the phone (to be measured, risk 8).

### 4.2 Pass 2: decode and split lines

- The file is read again in 64 KB pieces, skipping the BOM, and passed through the chosen chunked decoder, then `LineSplitter`.
- `LineSplitter` accepts `\r\n`, `\n` and `\r`, also mixed.
- Each line is cleaned: control characters (other than tab and form feed) are dropped, then the shared `normalizeBlockText` rules apply when the block is made (NFC, ligatures, whitespace).
- `cancel.checkpoint()` after every piece.

### 4.3 Paragraphs (spec 4.2, Q2, Q3)

- **Blank-line mode:** lines are joined with a space until a blank line (empty, or only spaces and tabs). That ends the paragraph.
- **Line mode:** every non-blank line is its own paragraph.
- **Form feed** (`\f`) anywhere in a line ends the paragraph there and sends a "new page" mark to the paginator (Q3). Text after it starts the next paragraph.
- No dehyphenation, and indentation is dropped (normalisation collapses it).
- Paragraphs are not held whole. Text goes to the paginator line by line, with a "paragraph end" mark at the end, so one 50 MB paragraph still uses little memory (4.4).

### 4.4 Virtual paginator (spec 4.3, Q5)

Settings, in a `VirtualPageSettings` class passed to the `TxtExtractor` constructor (like `paginationMode` for DOCX, so `ExtractionOptions` stays unchanged):

| Setting | Default | Meaning |
|---|---|---|
| `targetWords` | 400 | The page size aimed for (Q5) |
| `closeEnoughWords` | 350 | A paragraph that ends at or past this many words ends the page |
| `maxWords` | 800 | With no sentence end, force a break here (spec 4.3) |

**How a page fills:**
1. Text arrives line by line. The paginator keeps the current page's words, and the open paragraph's text on this page.
2. At a **paragraph end**: if the page has reached `closeEnoughWords`, the page closes. A paragraph end always counts as a sentence end (headings such as "CHAPTER I" have no full stop).
3. **Inside a paragraph,** once the page passes `targetWords`: the page closes at the sentence end closest to `targetWords`, before or after. The words after that point carry over to the next page, and the block on the closing page gets `continues: true`.
4. In **line mode,** a line end counts as a paragraph end only when the line ends with a sentence end. Otherwise it is treated as a space for paging. So a page never closes mid-sentence there either, while each line is still its own block.
5. **No sentence end by `maxWords`:** the page closes at the last line break before `maxWords`, or failing that at the last space. `continues: true` on the cut block.
6. A **form feed** closes the page at once, whatever its size. An empty page is never created: two form feeds in a row, or one at the very start, make no page.
7. At the **end of the file,** the last page closes. A file with no words gets one page with `hasText: false`.

"Closest sentence end" needs the words after `targetWords` too, so the paginator looks ahead up to `maxWords` before deciding. Memory is bounded by `maxWords` words, about 5 KB of text.

Words are counted the same way as `ChunkAssembler` counts them (split on single spaces after normalisation), so page sizes in the report match the manifest's totals.

**Same input, same output (spec 4.3):** the paginator uses only the text and the settings. Nothing depends on time, the phone or the order of isolate messages. A test runs each fixture twice and compares the bytes.

### 4.5 Shared sentence-end rule

ST-03's DOCX paginator has the rule as a private regex: `[.!?।]`, then any closing quotes or brackets, then whitespace or the end of the text. It moves to `shravya_extract_core/lib/src/text/sentences.dart` as `sentenceEnds(String text)`, returning the positions where a sentence ends. The DOCX paginator calls it instead. The DOCX corpus report and all 122 DOCX tests must give identical results after the move (task group A).

### 4.6 Chunks and manifest (spec 4.4)

- Shared `ChunkAssembler`, 20-page chunks, block IDs `p<page>-b<n>`, as ST-02 and ST-03.
- `pageKind: virtual`, every page `label: null`.
- **Title:** `pickTitle(null, fileName)`, which gives the file name without its extension.
- **Language:** shared `detectLanguage` on the first 5,000 or so characters.
- **Extractor:** name `shravya-txt`, version 0.1.0. Bumped whenever the output changes.
- **Report:** `TxtExtractionResult` adds the encoding found (`utf8`, `utf8Bom`, `utf16le`, `utf16be`, `windows1252`), the paragraph mode, and how many control characters were dropped. `likelyScanned` is always false.

### 4.7 Isolate, streaming, progress and limits

- Runs in the shared `IsolateExtractor`, unchanged.
- **Size:** over `options.maxBytes` (50 MB) is `txt.tooLarge` before any reading.
- **Pages:** more than `options.maxPages` (2,000) is `txt.tooLarge` as soon as page 2,001 starts (Q4). Chunks already sent are discarded by the caller (`sink.abort()`), as for the other formats.
- **Progress:** `ExtractionProgress(page, pageCount)`, where `pageCount` is an estimate until the end: the pages so far, scaled by the bytes read against the file size. The true count is given at the end. This is the same meaning as DOCX ("estimate until done").
- **First chunk:** sent once page 21 has started, after pass 1. For a 50 MB file, pass 1 is the main cost before the first chunk (risk 8).

## 5. Test and measurement plan, mapped to the spec's acceptance criteria

Test files are **generated in the tests** by `test/support/txt_builder.dart`, which writes any text in any of the five encodings, with a BOM or without, and with any line endings. Real files come from the corpus.

| Spec acceptance criterion | How it is checked |
|---|---|
| 1. Interface, isolate | The isolate tests from ST-02 and ST-03 run again with the TXT extractor. |
| 2. Validation, `virtual` | Every fixture and corpus file runs with `validateOutput: true`. |
| 3. Encodings | One fixture per encoding, with English, accented Latin and Hindi text, compared with the original string. A character split across two 64 KB pieces, in each encoding. Invalid bytes with undefined Windows-1252 values give `txt.encoding`. |
| 4. Paragraphs | Fixtures: wrapped text with blank lines; one line per paragraph with no blank lines; a few blank lines among many lines (line mode); blank lines holding spaces. |
| 5. Pages of about 400 words at sentence ends | Fixtures: many short paragraphs; one 3,000-word paragraph; Hindi with `।`; 2,000 words with no punctuation; form feeds; a custom `targetWords` of 100. Every page break is checked to be at a sentence end or paragraph end, except the no-punctuation case. |
| 6. `continues` | The 3,000-word paragraph: every part but the last has `continues: true`. |
| 7. Same output | Each fixture extracted twice in one test, the JSON compared byte for byte. |
| 8. Corpus | `tool/corpus_report.dart` writes `corpus/results/txt-report.md`, in CI and locally. |
| 9. Performance | The bench app on the Nord: a generated 500,000-word file and the largest corpus book. |
| 10. Cancel, progress, no network, pure Dart | Isolate cancel test on the 500,000-word file. The no-network CI step covers the new package. CI runs the tests on Windows and Linux. |
| 11. Every error | Fixtures: invalid UTF-8 with an undefined Windows-1252 byte (`txt.encoding`), a PNG and a ZIP renamed to `.txt` (`txt.unsupported`), a file over `maxBytes`, a file of over 2,000 pages with a small `maxPages` (`txt.tooLarge`), and cancel. |

**Unit tests** cover pass 1 alone (each encoding, the UTF-16 pattern, blank-line mode thresholds), each decoder with pieces split at every position, `sentenceEnds`, and the paginator alone (fed lines directly).

**Scoring** reuses `shravya_extract_core/corpus.dart`, with the strict page check from ST-03 (the passage's own text, not letters in order). It adds:
- **Encoding:** the encoding found against `SOURCES.md`.
- **Every character:** the whole file decoded by Python's codec in CI (independent of our decoders), with whitespace removed, against our output with whitespace removed.
- **Page rule:** each page's word count, and whether it ends at a sentence end, a paragraph end, a form feed or a forced break.
- **Same output:** each file extracted twice, the output hashed.

## 6. Corpus

- **Sources:**
  - Public-domain books from Project Gutenberg, chosen from authors who died before 1955, so the text is public domain in India and the UK too, not only the US. Gutenberg's licence text inside each file is kept unchanged.
  - UK government text under the Open Government Licence (GOV.UK pages saved as text).
  - Hindi: a public-domain text (for example from Hindi Wikisource, an author who died before 1955).
- **Encodings not found in the wild are made from corpus files:** UTF-16 LE and BE, UTF-8 with a BOM, and Windows-1252 (an English text with `£`, `é` and curly quotes). They are made by a script in CI or locally (Python's codecs), and recorded in `SOURCES.md` as made from their source.
- **Ground truth:** `tool/draft_ground_truth.dart` picks 3 passages per file at about 20%, 50% and 80% through. It uses its own simple reader (Python's decoding, in CI, as the independent check), not the extractor. Each passage is checked once by hand against the file opened in a text editor.
- Your own TXT files go in `corpus/local/`, as with PDF and DOCX.

## 7. Dependencies

| Package | Use | Licence |
|---|---|---|
| `shravya_extract_core` (path) | Interface, isolate runner, normalisation, language, chunking, sentence ends, scoring | Ours |
| `shravya_contracts` (path) | Models and validation | Ours |
| `meta` | `@immutable` | BSD-3-Clause |
| `dart:convert`, `dart:io` | UTF-8, Latin-1, line splitting, file reading | Dart SDK (BSD-3-Clause) |

No new outside packages.

## 8. Risks

| # | Risk | Mitigation |
|---|---|---|
| 1 | Moving the sentence-end rule changes DOCX output | Task group A: the DOCX tests and corpus report give identical results before any TXT code lands. |
| 2 | Blank-line mode picked wrongly (a wrapped book with very long paragraphs reads as line mode) | Line mode never breaks a page mid-sentence (4.4, step 4), so pages stay correct. Only paragraphs are shorter. The threshold is measured on the corpus and can be tuned. |
| 3 | Windows-1252 chosen for a file in another old encoding (Cyrillic, ISCII) | Accepted (spec Q1): the letters come out wrong, but no crash. The report shows the encoding found, and ST-07 can warn later. |
| 4 | UTF-16 without a BOM in a script other than Latin or Devanagari is missed | Rare (Windows Notepad writes a BOM). It then fails the binary check with `txt.unsupported`, which is clear. |
| 5 | A page can't find a sentence end near 400 words in dialogue-heavy text ("Yes," he said) | The closest sentence end is used, before or after, up to 800 words. The report measures how many pages fall outside 300 to 500 words (spec 6, at least 95% inside). |
| 6 | Language detection on Hindi with English quotes | The shared detector, as in ST-02. Reported only. |
| 7 | Very large files: 50 MB is about 20,000 pages, over the 2,000-page limit | Stops with `txt.tooLarge` (Q4), as soon as page 2,001 starts, so it is quick. |
| 8 | Pass 1 adds time before the first chunk on a big file | The scan builds no strings. Measured on the Nord: if a 50 MB file's scan passes 1 s, pass 1 stops checking UTF-8 after the first few MB and pass 2 checks the rest, falling back with a clear `txt.encoding` if a bad byte appears late. Decided in task G if needed. |

## 9. Out of this plan

- Headings and the section list (ST-05). Repeated-line removal (ST-06). User-facing messages (ST-07).
- File type checks, the `.txt` filter and "Paste text" (ST-09). Pasted text is saved as a UTF-8 file and read by this extractor.
- Markdown and other text formats (later, if needed).
