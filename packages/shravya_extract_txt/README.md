# shravya_extract_txt

On-device TXT extraction for Shravya. It turns a plain text file into an
ST-01 document map (`shravya_contracts`): a manifest plus text chunks of 20
pages. Pages are **virtual**: about 400 words each, made by a fixed rule.

- **Pure Dart, no native code, no outside packages.** Only `dart:` libraries
  and our own packages, so it builds and tests anywhere.
- **No network.** A CI step fails if network code or a network package
  appears.
- **Same interface as PDF and DOCX.** `TxtExtractor` implements the
  `Extractor` interface from `shravya_extract_core` and runs in
  `IsolateExtractor`, off the UI thread.
- **Version:** `txtExtractorVersion`, recorded in every manifest.

Spec, plan and tasks: `specs/ST-04-txt-extraction/`.

## How it reads a file

The file is read twice, in 64 KB pieces, never whole.

1. **Pass 1 (check)** scans the bytes once, building no text:
   - **Encoding:** a byte order mark decides it. Otherwise UTF-16 is found
     from its byte pattern, then the file is checked as UTF-8, and a file
     that is not valid UTF-8 is read as Windows-1252, unless it holds a byte
     Windows-1252 leaves undefined. A UTF-8 file cut off inside its last
     character (a broken download) is still UTF-8 (ST-07).
   - **Not text:** zero bytes or many control characters mean
     `txt.unsupported`.
   - **Paragraph mode:** blank-line mode if the first 64 KB has at least 1
     blank line per 40 text lines; otherwise every line is a paragraph.
2. **Pass 2 (read)** decodes the pieces, splits lines (`\r\n`, `\n` or
   `\r`), builds paragraphs, and makes pages.

`TxtExtractionResult` says what pass 1 found: `encoding`, `hadBom`, `mode`,
and how many control characters were dropped.

## Pages

`pageKind` is `virtual` and page labels are `null`. Pages are set by
`VirtualPageSettings`, passed to the `TxtExtractor` constructor:

| Setting | Default | Meaning |
|---|---|---|
| `targetWords` | 400 | The page size aimed for |
| `closeEnoughWords` | 350 | A paragraph that ends at or past this many words ends the page |
| `maxWords` | 800 | With no sentence end, a page is forced to break here |

- A page closes at the sentence end closest to `targetWords`, before or
  after. A paragraph split over pages has `continues: true` on every part
  but the last.
- Sentence ends follow the shared rule in `shravya_extract_core`
  (`sentenceEnds`): `.`, `!`, `?` or `।`, not after "e.g.", "Dr." and similar.
- A form feed (`\f`) starts a new page.
- **The same file and settings always give the same pages,** so a saved
  position stays on its page.
- A file with no text has one page with `hasText: false`.

## Sections (ST-05)

A paragraph of at most 20 words that starts with "Chapter", "Part", "Book"
(title case or capitals) or "अध्याय", then a number or a Roman numeral, is a
level-1 section ("CHAPTER XXXVIII.", "Chapter 12 The End"). A run of 2 or
more such lines in a row is a contents list, not chapters. Nothing else in a
text file is a section. `TxtExtractionResult.sectionSource` is
`chapterLines` or `none`.

## Cleanup (ST-06)

A paragraph that is only a page number ("12", "Page 12", "- 12 -", at most 6
words) gets `role: pageNumber`, so it is not read aloud. Line-end hyphens are
not joined in text files: split words there are rare. Sections come
only from chapter lines, so nothing is marked as reference.

## Errors

| Code | When |
|---|---|
| `txt.encoding` | Not valid UTF-8, and holds bytes Windows-1252 leaves undefined |
| `txt.unsupported` | Not a text file (zero bytes or many control characters) |
| `txt.tooLarge` | Over `maxBytes` (50 MB), or more than `maxPages` (2,000) pages |
| `extract.cancelled` | The caller cancelled |

An empty file, or one with only spaces and blank lines, is not an error: its
verdict is `empty` (ST-07), and its page is `blank`.

## Usage

```dart
final runner = IsolateExtractor(txtFactory); // txtFactory: () => const TxtExtractor()
final result = await runner.extract(input, sink, onProgress: print);
```

Progress gives the pages done and an estimate of the total (pages so far,
scaled by the share of the file read), and the true total at the end.

## Checks

- `dart test`: about 80 tests. The fuzz check (ST-07) is left out of a
  normal run: `dart test -P fuzz`. CI runs them on Linux and Windows (`txt` job),
  and on macOS.
- **Corpus:** `corpus/txt/` holds 10 files: 4 public-domain books, a Hindi
  story, and 5 encoding and layout variants made by `make_variants.py`.
  `corpus/txt/reference.py` drafts ground truth and writes reference text
  with Python's own codecs, independent of this package.
- **Report:** `dart run tool/corpus_report.dart --reference DIR` writes
  `corpus/results/txt-report.md`. The `txt-corpus` CI job runs it.
- **Bench:** `tools/extract_bench` runs this extractor on a generated
  500,000-word file, Moby Dick and a 49 MB file. Results are in
  `corpus/results/performance.md`.
