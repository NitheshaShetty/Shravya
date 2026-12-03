# ST-07 · Empty, image-only and corrupted files: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-03 |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

Most of the detection is already there. The extractors stop with a typed
error code, every page says whether it has text, and DOCX already tells
password-protected and old `.doc` files apart. This story adds four things on
top:

1. `ChunkAssembler` counts **readable words** (body and reference roles) and
   marks each page **text, picture only or blank** when its chunk is sent,
   once the roles are final. The extractors tell it which pages hold pictures.
2. A pure function in the core turns a finished extraction into a
   **verdict**.
3. A table in the core gives every error code and verdict a **message**.
4. A **broken-file and fuzz test kit** proves that damaged files always end in
   a known code.

The map's page gets one optional field, as contract version 1.1.

## 2. Library choice

Nothing new. PDF pictures come from PDFium's page objects (`FPDFPage_CountObjects`,
`FPDFPage_GetObject`, `FPDFPageObj_GetType`, and `FPDFFormObj_*` for pictures
inside form objects), all in `pdfium_dart` 0.4.4. Password-protected test PDFs
are made with qpdf, already used in CI.

## 3. Package layout

| Package | Change |
|---|---|
| `shravya_contracts` | Page field `content` (optional), schema 1.1, a semantic rule, examples. Version 0.2.0. |
| `shravya_extract_core` | `PendingPage.pictures`; page content and readable words in `ChunkAssembler`; `ExtractionReport` gets `readableWords`, `textChars` and `verdict` (replaces `likelyScanned`); `assess()` (verdict); `messages.dart` (keys, titles, texts); `sniffFormat()`; new code `docx.legacyDoc`; a shared broken-file and fuzz test kit under `testing/`. |
| `shravya_extract` (PDF) | Picture check on pages that may need it; counts characters for the unreadable-text rule. Version 0.11.0. |
| `shravya_extract_docx` | Pictures per estimated page; `.doc` gives `docx.legacyDoc`. Version 0.4.0. |
| `shravya_extract_txt` | Nothing new to detect; uses the shared verdict and tests. Version 0.4.0. |
| `tools/extract_bench` | Shows the verdict instead of `likelyScanned`. |

## 4. Key design

### 4.1 Contract 1.1 (spec 4.2, Q2)

- `PageInfo` gets `content`: `text`, `pictureOnly` or `blank`. Optional, so
  1.0 maps stay valid and 1.0 readers ignore it.
- Extractors write `schemaVersion: "1.1"`. Readers accept any 1.x.
- New semantic rule: `content: text` needs at least one block on the page.
  (A page with blocks can still be `pictureOnly` or `blank`, when all its
  blocks are headers, footers or page numbers.)
- `hasText` keeps its meaning (any block at all). The player should use
  `content` when present.
- The ST-01 examples gain `content`, and a new invalid example is added
  (`content: text` with no blocks). The ST-01 spec gets a short changelog
  line.

### 4.2 Page content and readable words (spec 4.1, 4.2)

- `PendingPage` gets `bool pictures` (default false), set by the extractor.
- When `ChunkAssembler` sends a chunk, the roles are final. For each page in
  the chunk it then sets `content`:
  - **text** if any block has role body or reference;
  - otherwise **pictureOnly** if `pictures`;
  - otherwise **blank**.
- It counts readable words (body and reference) for the report. Page infos
  are rebuilt at that point; nothing already sent changes, because page infos
  go out only in the manifest at the end.

### 4.3 Pictures per format

- **PDF.** The object check runs only on pages that might need it, so text
  pages cost nothing extra: pages with no blocks, or whose blocks all lie in
  the header and footer bands.
  - A page "has pictures" when it holds an image object (also inside a form
    object, one level deep), or more than 20 path objects (a drawing, not
    just a rule or a border).
  - The 20 is a starting value, checked on the corpus and the generated files.
- **DOCX.** The body reader already counts drawings; it now also records
  which block, and so which estimated page, each one belongs to.
- **TXT.** Never pictures.

### 4.4 Verdict (spec 4.1, Q1, Q5)

`ExtractionVerdict assess(Manifest m, ExtractionReport r)` is a pure
function. Its result holds:
- the kind: `readable`, `empty`, `scanned` or `unreadableText`;
- the pages with no readable text (picture-only and blank listed apart);
- for `scanned`, how many pages do have text (Q1: the app offers to play
  them).

The rules are the spec's, in order:
1. no readable words and no pictures: `empty`;
2. PDF with at least 80% of pages not `text`, or DOCX with pictures and fewer
   than 20 readable words: `scanned`;
3. PDF with unmapped characters over 20% of the text characters: `unreadableText`;
4. otherwise `readable`.

The report gets `readableWords`, `textChars` (characters on text pages, for
rule 3) and `verdict`. `likelyScanned` is removed; its users (the corpus
reports and the bench) switch to `verdict`.

### 4.5 Messages (spec 4.3, Q4)

`UserMessage messageFor(String code)` and `messageForVerdict(...)` read a const
table. Each `UserMessage` has a `key`, a `title`, `what` and an optional `todo`.

- English only for now. The keys are stable (`error.pdf.encrypted`,
  `verdict.scanned`), so ST-08 can add translations.
- `ExtractionErrors.all` lists every code. A test checks that each one has a
  message.
- One wording rule is tested: none of the words PDFium, ZIP, XML, encoding,
  isolate or parse appears in a message.

### 4.6 File type from content (spec 4.6, Q3)

`SniffedFormat sniffFormat(String path)` reads the first 1,024 bytes, and for
ZIP files the list of names at the end of the file. It returns one of:

| Result | How it is recognised |
|---|---|
| `pdf` | `%PDF-` in the first 1,024 bytes |
| `docx` | a ZIP holding `word/document.xml` |
| `zipOther` | another ZIP |
| `ole` | an old `.doc`, or a protected `.docx` |
| `image` | PNG, JPEG, GIF, WebP or HEIC magic bytes |
| `text` | anything else |

ST-09 will use it to pick the extractor whatever the file is called; the
mapping from each result to a format is in the core.

The DOCX extractor changes `.doc` from `docx.unsupported` to the new
`docx.legacyDoc` (its own message). Strict Open XML stays `docx.unsupported`.

### 4.7 Broken files and fuzz kit (spec 4.4, 4.5)

- **Broken files** are made in each package's test setup by a shared
  generator in `testing/` (pure Dart), from files already in the repo:
  zero bytes, random bytes, cut at 10/50/90%, bytes changed in the middle,
  wrong-type swaps, a ZIP that isn't a Word file, a Word file without its
  main part, broken XML inside.
  - PDF password files (open password; owner password only) are made with
    qpdf in the CI step that already makes the encrypted fixture.
  - The encrypted Word fixture already exists.
- **Fuzz:** a seeded generator makes 200 damaged copies per format, from 3
  corpus files each: random byte changes, cut-outs and cut-offs.
  - Each copy runs through `IsolateExtractor` with a 10-second limit. A copy
    that passes the limit counts as a hang, and the isolate is killed.
  - The outcome must be a success or a code in `ExtractionErrors.all` other
    than `extract.internal`.
  - Runs as a tagged test (`fuzz`): DOCX and TXT on the PC, PDF in CI.
  - Each failure prints its seed and copy number, so it can be replayed.

### 4.8 Owner-password PDFs (spec 4.4)

PDFium opens these without a password, so they should already work. A test
makes sure they do (qpdf: empty user password, an owner password, copying
not allowed).

## 5. Test and measurement plan, mapped to the spec's acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Specific messages for damaged and protected files | Broken-file tests check the code; the messages test checks each code has wording. |
| 2 | No readable text gives `empty` | Core tests on `assess`; generated empty DOCX, TXT and blank PDF. |
| 3 | Mostly pictures gives `scanned` | Generated picture-only PDF and DOCX; the scanned NASA index in the corpus. |
| 4 | Pages marked | Generated PDF with picture pages in the middle and blank pages; DOCX with a picture page; checks on `content`. |
| 5 | Owner-password PDF reads | A qpdf-made fixture test. |
| 6 | Broken and fuzz files end in known codes, in time | The broken-file tests and the fuzz runs (4.7). |
| 7 | No false verdicts on the corpus | A "Verdict" column in the PDF, DOCX and TXT corpus reports, gated: every file `readable` except the scanned index (`scanned`). |
| 8 | Performance | DOCX and TXT on the PC (compiled, median of 7); PDF with `pdf-timing.yml` (same job, against ST-06's version). |
| 9 | Validation; Linux and macOS identical | Validation stays on in every test and report; the CI `compare` job. |

## 6. Corpus

- No new real documents. The broken and fuzz files are made from files
  already in the repo, so nothing new needs a licence check.
- Generated verdict files (blank, picture-only, mixed PDFs; picture-only and
  empty DOCX; empty and blank TXT) are built in test setup, like the earlier
  fixtures.

## 7. Dependencies

None new.

## 8. Risks

| Risk | What we do |
|---|---|
| The fuzz run finds real bugs in PDFium itself (a native crash takes down the whole process) | The fuzz runs each copy in its own isolate, but a native crash still ends the test. Any such crash is recorded with its seed, and the copy is checked against a newer PDFium build. If it can't be fixed in this story, it's written down for you to decide (G2). |
| Picture detection calls a scanned page with a faint text layer "text" | The rule counts readable text only, so page numbers and running headers don't count; tested on the scanned index. |
| A drawing-heavy page (charts with labels) is called text | Correct: it has words to read. |
| Contract change breaks an old reader | The field is optional, 1.0 maps stay valid, and old readers ignore it (ST-01 7). |
| CI minutes are low until the repo is public | Most work runs on the PC (core, DOCX, TXT). PDF changes are batched into as few pushes as possible, after asking. |

## 9. Out of this plan

- The import screen and picker (ST-09), and the player's skipping (ST-11, ST-13).
- Passwords, OCR, repair.
- Translations of the messages (ST-08 and later).
