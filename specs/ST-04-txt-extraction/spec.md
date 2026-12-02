# ST-04 · TXT extraction with virtual pages: Spec

| | |
|---|---|
| **Story** | [ST-04](../../docs/story.md#st-04--txt-extraction-with-virtual-pages) |
| **PRD** | 8.2, 8.3, 8.7.1 (Page definition by file type), 10, 11 (Performance) |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md), Done: the document map contract. [ST-02](../ST-02-pdf-extraction/spec.md) and [ST-03](../ST-03-docx-extraction/spec.md), Done: the `Extractor` interface, the isolate runner, the shared core and the corpus tools. |
| **Decision it follows** | [ADR 0001](../../docs/decisions/0001-on-device-extraction.md): extraction runs on the device. |
| **Status** | Done, 2026-12-02. See [verification](verification.md) |
| **Next** | [plan.md](plan.md) |

## 1. Why

TXT is a Must-have format (PRD 8.2). People keep notes, articles, transcripts and books as plain text, and ST-09's "Paste text" will create a TXT-style document too.

A text file has **no pages at all**, and no styles. So:
- **Text** is easy, once the bytes are decoded correctly. The hard part is the encoding: the file does not say which one it uses.
- **Pages** are not estimated, they are **made up by a fixed rule**: about 400 words each, breaking only between sentences. The PRD calls them **virtual pages** (PRD 8.7.1). They give the user a stable "Go to page 12", and the same file always gives the same pages.

## 2. Scope

**In scope**
1. Turn a text file into an ST-01 document map, through the same `Extractor` interface as ST-02 and ST-03, unchanged.
2. **Encodings:** UTF-8 (with or without a BOM) and UTF-16 (little or big endian). Bytes that can't be decoded give a clear error (section 7, Q1).
3. **Paragraphs** split on blank lines (Q2).
4. **Virtual pages** of about 400 words, a setting, breaking only between sentences. `pageKind` is `virtual`.
5. Document-level fields: fingerprint, title, language, totals.
6. Streaming: bounded memory, cancellable, progress, and the first pages usable early, also for very large files.
7. A **TXT corpus** with ground truth and measured results.

**Out of scope**

| Not here | Where | What ST-04 produces instead |
|---|---|---|
| Headings and the section list | ST-05 | Every block is a `paragraph`. `hasSections: false`. ST-05 may later find headings in plain text (for example a short line in capitals). |
| Markdown (`.md`) formatting | Later, if needed | A Markdown file read as TXT keeps its `#` and `*` characters as text. |
| Removing repeated lines (page headers in text exported from a PDF) | ST-06 | Kept as text. |
| Explaining empty and unreadable files to the user | ST-07 | A typed error or an empty page only (section 7). |
| Checking the file type or extension, and "Paste text" | ST-09 | The extractor reads whatever file it is given as text. Pasted text is saved by ST-09 and read by this extractor. |

## 3. Terms

| Term | Meaning |
|---|---|
| **Encoding** | How the file's bytes stand for letters. UTF-8 is the modern default. Windows Notepad's "Unicode" is UTF-16. Older Windows files often use Windows-1252. |
| **BOM** | A few bytes at the start of a file that say which Unicode encoding it uses. Optional for UTF-8. |
| **Virtual page** | A numbered slice of about 400 words, made by Shravya. It matches no printed page. |
| **Sentence end** | `.`, `?`, `!` or the Devanagari danda `।`, followed by a space or the end of the paragraph. Closing quotes and brackets right after it belong to the sentence. The same rule ST-03 uses to split paragraphs over pages. |

## 4. Requirements

### 4.1 Decoding

- The encoding is chosen in this order:
  1. **A BOM** decides it: UTF-8, UTF-16 LE or UTF-16 BE. The BOM is not part of the text.
  2. **UTF-16 without a BOM** is recognised from its pattern of zero bytes (in English text, every other byte is zero).
  3. **Otherwise UTF-8.**
  4. **If the bytes are not valid UTF-8,** see Q1.
- Line endings `\r\n`, `\n` and `\r` are all accepted, also mixed in one file.
- Text normalisation is the same as ST-02 and ST-03: NFC, ligatures expanded, whitespace collapsed, non-breaking spaces made ordinary. Control characters other than tab, line feed, carriage return and form feed are dropped.
- **A file that is not text** (for example an image or a ZIP renamed to `.txt`) gives `txt.unsupported`. It is recognised by zero bytes that don't follow the UTF-16 pattern, or by many control characters.

### 4.2 Paragraphs and blocks

- **A paragraph ends at a blank line** (a line that is empty or holds only spaces). Single line breaks inside a paragraph become a space, so text wrapped at 70 or 80 characters reads as one paragraph.
- **A file with no blank lines at all** is treated as one paragraph per line (Q2). Otherwise, a 300-line poem or list would become one block.
- One block per paragraph, `kind: paragraph`, `role: body`. Indentation is dropped.
- A word split by a hyphen at the end of a line (`exam-` then `ple`) is kept as it is: no dehyphenation. Plain text files rarely do this.
- **Form feed** (`\f`, the old "new page" character, found in some exported files) ends the paragraph and starts a new virtual page (Q3).

### 4.3 Virtual pages

- `pageKind` is `virtual`. Every page has `label: null`. The UI shows them as virtual pages (PRD 8.7.1).
- **Target:** 400 words a page. It is a setting of the TXT extractor (not of the shared `ExtractionOptions`, which stay unchanged), as `paginationMode` is for DOCX.
- **How a page fills:** whole paragraphs are added in order. When the next paragraph would take the page past 400 words, the page is split inside that paragraph **at the sentence end closest to 400 words**. The rest carries on to the next page. A page may therefore hold somewhat more or fewer than 400 words.
- A paragraph split over pages becomes two blocks, with `continues: true` on the first (ST-01 4.3).
- **A paragraph that ends close to the target** ends the page there, rather than starting a new paragraph with only a few words. "Close" is set in the plan.
- **No sentence end for a long stretch** (for example a list of words with no punctuation): the page is split at a line break, or failing that at a space, once the page reaches twice the target (800 words). The first part gets `continues: true`. This is the only case where a page breaks mid-sentence.
- **The same file and setting always give the same pages.** Pages don't depend on the phone, screen or font. So a saved position on page 57 stays on page 57.
- A file with no text at all has one page, with `hasText: false`.

### 4.4 Document-level fields

| Field | Rule |
|---|---|
| Fingerprint | SHA-256 of the file's bytes, as in ST-02. |
| Title | The file name without its extension (ST-01 4.1). A text file has no title metadata. |
| Language | Detected from the text, as in ST-02. |
| Totals | Page count and word count. Sections are 0. |
| Extractor | `txt` plus its version. |
| Chunk size | `chunkPages` = 20, as in ST-02. |

### 4.5 Performance and resources

The same reference phone and release-build method as ST-02.

| Measure | Budget |
|---|---|
| First 20 pages ready | ≤ 1 s |
| 500,000-word TXT (about 1,250 pages, ST-01's largest supported document), whole document | ≤ 10 s |
| Peak extra memory, for any TXT up to 50 MB | ≤ 150 MB |
| UI, cancel, progress | As ST-02: off the main thread, cancel within 1 s, progress reported as the work goes on |

- The file is read and decoded **in pieces**, not loaded whole, so a 50 MB file stays within the memory budget.
- **Decided 2026-12-02 (H3):** the 1 s first-chunk budget applies to files within the page limit (`maxPages`), and every such file meets it on the Nord (0.12 s for 500,000 words). A file over the limit, such as a 49 MB text file of about 26,000 pages, is refused with `txt.tooLarge`; in a test with the limit raised, its first chunk took 1.39 s, because the whole file is checked and fingerprinted first. Accepted.
- 50 MB of plain text is about 8 million words, or about 20,000 virtual pages. This is past the shared page limit (`maxPages`, 2,000), so such a file stops with `txt.tooLarge` (Q4).

### 4.6 Interface, privacy and dependencies

- Uses the shared `Extractor` interface and `IsolateExtractor` **unchanged**. New error codes are added to `ExtractionErrors`.
- No network calls (ADR 0001). The CI no-network check covers the new code.
- **Pure Dart, no native code.** Any package used must allow commercial use, and its licence is recorded in the plan.

## 5. Edge cases

| Case | Expected |
|---|---|
| UTF-8 with a BOM | BOM dropped, text read. |
| UTF-16 from Windows Notepad ("Unicode") | Read. |
| Windows-1252 file with accented letters (`café`) | See Q1. |
| Text wrapped at 72 characters with blank lines between paragraphs | One block per paragraph, lines joined with spaces. |
| One line per paragraph, no blank lines (notes, a list) | One block per line (Q2). |
| One paragraph of 3,000 words | Split over about 8 pages at sentence ends, all parts but the last with `continues: true`. |
| 2,000 words with no punctuation | Split at a line break or space every 800 words or less. |
| Mixed English and Hindi | Both are extracted. The language is the dominant one, or `unknown`. |
| Empty file, or only spaces and blank lines | One page, `hasText: false`. Not an error (ST-07 explains it). |
| A binary file renamed to `.txt` | `txt.unsupported`. |
| A file over 50 MB, or over 2,000 virtual pages | `txt.tooLarge`. |
| Very long line with no line breaks at all (a one-line file of 1 MB) | Read normally. Memory stays within budget. |

## 6. Quality corpus and acceptance thresholds

**Corpus:** at least **10 real TXT files**, plus generated test files for the edge cases. The same source rule as ST-02 and ST-03: openly licensed files in the repo (for example public-domain books from Project Gutenberg, and government text under the Open Government Licence), and your own files tested locally from a git-ignored folder.

| Kind | At least |
|---|---|
| UTF-8 without a BOM | 3, including 2 of 100,000 words or more |
| UTF-8 with a BOM | 1 |
| UTF-16 (made by re-saving a corpus file) | 2, one of each byte order |
| Hard-wrapped lines with blank lines between paragraphs | 2 |
| One line per paragraph | 1 |
| Windows-1252 | 1 (Q1) |
| In Hindi or another Indic script | 1 (reported only, as in ST-02) |

**Ground truth:** for each file, 3 sample passages with the expected text in order. Pages need no outside reference: virtual pages are defined by the rule in 4.3, so they are checked against the rule itself.

**Thresholds:**

| Measure | Threshold |
|---|---|
| Encoding detected correctly | 100% of files |
| Text completeness against ground truth | ≥ 99.5% |
| Every character of the decoded file appears in the output, in order, apart from whitespace and dropped control characters | 100% of files |
| Reading order correct on sample passages | 100% |
| Page breaks fall at a sentence end (except the no-punctuation case in 4.3) | 100% |
| Pages within 300 to 500 words, apart from the last page, form-feed pages and pages ending at a paragraph end | ≥ 95% of pages |
| The same file gives byte-identical output on every run | 100% |
| Output passes ST-01 validation | 100% of files |
| Performance budgets (4.5) | Met on the reference phone |

## 7. Errors

| Error | When |
|---|---|
| `txt.encoding` | The bytes can't be read as text in any supported encoding (Q1). |
| `txt.unsupported` | The file is not a text file (4.1). |
| `txt.tooLarge` | Over the size limit (50 MB, PRD 8.2), or more than `maxPages` virtual pages (Q4). |
| `extract.cancelled` | The caller cancelled. |

An empty file is not an error: it gives one page with `hasText: false`.

## 8. Acceptance criteria

1. A TXT extractor implements the shared `Extractor` interface unchanged, and runs in `IsolateExtractor`.
2. Its maps pass ST-01 validation for every file in the corpus, with `pageKind: virtual`.
3. UTF-8 (with and without a BOM) and UTF-16 (both byte orders, with and without a BOM) are decoded correctly. Unreadable bytes give `txt.encoding`.
4. Paragraphs are split on blank lines, and a file without blank lines gives one paragraph per line.
5. Virtual pages hold about 400 words (a setting), and break only at sentence ends, except in the no-punctuation case in 4.3.
6. A paragraph split over pages has `continues: true` on every part but the last.
7. The same file and setting always give the same output.
8. The corpus exists with ground truth, and the thresholds in section 6 are met, or the misses are recorded and a decision is taken.
9. The performance budgets in 4.5 are met on the OnePlus Nord 5G with a release build.
10. Cancel within 1 s, progress reported, no network calls, pure Dart with no native code.
11. Each error in section 7 is produced by at least one test.

## 9. Open questions

| # | Question | Answer |
|---|---|---|
| Q1 | A file that is not valid UTF-8 (for example an older Windows file in Windows-1252, with `é` or `£`): read it as Windows-1252, or give `txt.encoding`? | **Decided 2026-12-02:** **Read it as Windows-1252** when the bytes look like ordinary text (letters, spaces, punctuation, few control characters). Otherwise give `txt.encoding`. Windows-1252 accepts almost any byte, so without the "looks like text" check nothing would ever fail. Other old encodings (for example Indian ISCII) are not detected; they give `txt.encoding` or wrong letters. |
| Q2 | A file with no blank lines: one paragraph per line, or the whole file as one paragraph? | **Decided 2026-12-02:** **One paragraph per line.** Files without blank lines are usually notes, lists or one paragraph per line, and one huge block would make the preview and "Start from here" useless. If a file has only a few blank lines among very many lines, it still counts as "has blank lines" (the plan sets the rule). |
| Q3 | Should a form feed (`\f`) start a new virtual page? | **Decided 2026-12-02:** **Yes.** It is the author's own "new page" mark, as an explicit page break is in DOCX. Pages then follow the 400-word rule again. |
| Q4 | A file of more than 2,000 virtual pages (more than about 800,000 words): stop with `txt.tooLarge`, or raise the page limit for TXT? | **Decided 2026-12-02:** **Stop with `txt.tooLarge`,** using the shared limit as PDF and DOCX do. ST-01 needs to support 1,000 pages and 500,000 words, and 2,000 pages is double that. ST-07 explains the error. The limit can be raised later if users need it. |
| Q5 | Is 400 words the right default page size? | **Decided 2026-12-02:** **Yes, 400** (PRD 8.7.1's example). It is about one printed page of a paperback, and about 3 minutes of listening. |
