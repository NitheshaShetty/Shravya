# ST-09 · Document import and validation: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-03 |
| **Status** | Plan approved, 2026-12-03 |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

The app gets an **import flow** in the Home tab, driven by one Riverpod
controller with a small set of states (picked, checks failed, reading, ready,
problem). The picker and the reader sit behind two small interfaces, so
widget tests use fakes and never open a real picker or the PDF engine. On
pick, the file is copied into a private folder for this import, the **quick
checks** run (size and ST-07's `sniffFormat`), and the import screen shows
the result. Continue runs the right extractor (PDF, DOCX or TXT) in its
background isolate, as the bench app does, writing the map and chunks into the
same folder. The result is shown with ST-07's messages. Paste text writes a
UTF-8 `.txt` file into a new import folder and goes the same way.

## 2. Before anything: C++ tools on the PC (decided 2026-12-03)

With the PDF package in the app, `flutter test` needs a C compiler for the
PC (PDFium's build step compiles one small C file). You install **Visual
Studio Build Tools** with **Desktop development with C++**. This also lets
`packages/shravya_extract` tests run on the PC, so fewer CI runs are needed.
Then `CLAUDE.md` "Machine limits" is updated.

## 3. Library choices

| Need | Package | Why |
|---|---|---|
| The phone's picker | `file_picker` | Widely used; Android's system picker and the iOS Files app; filters by extension; no storage permission. |
| Private folder | `path_provider` | The app's support folder (not visible to other apps, not backed up to the user's files). |
| Document id | `uuid` | ST-01 needs a UUID v4 per document. |
| PDF engine binaries on phones | `pdfium_flutter` | As in the bench app. |
| Extraction | `shravya_extract`, `shravya_extract_docx`, `shravya_extract_txt`, `shravya_extract_core`, `shravya_contracts` (path) | ST-02 to ST-07. |

## 4. Key design

### 4.1 Files (spec 4.7, Q2)

```
<app support>/imports/<documentId>/
  source.pdf | source.docx | source.txt   the private copy
  manifest.json                            the ST-01 map, written on Ready
  chunks/0001.json ...                     the text chunks
```

- `ImportStore`: `create()`, `copyIn(path)` (copy, or move when the picker
  already gave a private cache copy), `writeChunk`, `writeManifest`,
  `delete(id)`, `deleteAllExcept(id)`.
- At app start, any import folder that isn't the current Ready one is
  deleted (left over from a closed app). Until ST-18, at most one Ready
  import is kept.
- "Out of space" is a `FileSystemException` with the "no space" OS error;
  it becomes `import.noSpace`.

### 4.2 Quick checks (spec 4.4)

A pure function `quickCheck(path, size) → QuickCheckResult` using ST-07's
`sniffFormat`:

| Sniffed | Result |
|---|---|
| size 0 | problem `verdict.empty` (Nothing to read) |
| size > 50 MB (`ImportLimits.maxBytes`) | problem `error.pdf.tooLarge` wording |
| `pdf`, `docx`, `text` | ok, with the type |
| `ole` | problem `import.oldOrLockedWord` (Q3) |
| `image`, `zipOther` | problem `import.notSupported` |
| read error | problem `import.cantOpen` |

The limit and ST-07's `ExtractionOptions.maxBytes` use the same constant.

### 4.3 The controller (spec 4.3, 4.5)

`ImportController` (Riverpod `Notifier<ImportState>`), states:

| State | Screen shows |
|---|---|
| `Idle` | Home card only |
| `Copying` | import screen, "Opening file..." (large files take a moment) |
| `Checked(info, problem?)` | name, size, type; the problem or Continue; Remove |
| `Reading(info, page, pageCount)` | "Reading your document..." and Cancel |
| `Ready(info, summary, skippedPages)` | "Ready: 120 pages, 8 sections." and the skipped-pages line |
| `Problem(info, message, textPages?)` | the ST-07 message; "Choose another file"; for scanned with some text pages, "Listen to the N pages with text" |

- Reading uses one `IsolateExtractor` per format, made on first use and kept
  while the app runs (PDFium loads once).
- Cancel uses ST-07's `CancelToken`; the sink's `abort()` deletes the chunks
  written so far.
- `validateOutput` is on in debug builds, off in release (as ST-01 says).
- Reading progress (page of pages) is kept in the state for ST-20; this story
  shows only the line, no bar.

### 4.4 Messages (spec 7, ST-08 4.6)

The app's text lives in `app_en.arb`. ST-07's approved messages live in
`shravya_extract_core` (English, with keys). To keep both in step, the ARB
gets one entry per ST-07 key (for example `error.pdf.encrypted` →
`errorPdfEncryptedTitle`, `...What`, `...Todo`), and a test fails if any
ARB text differs from the core text. The 4 new `import.*` messages are added
to the ARB only. Screens look messages up by key through one function.

### 4.5 Screens

- **Home card:** the mockup's card in full (chips, "up to 50 MB", the wave
  bars, two buttons: white "Choose a file", outlined "Paste text").
- **Import screen** (`/home/import`, pushed on the Home tab's stack, so the
  bottom bar stays): a file card (type icon, name with a middle ellipsis,
  size and type), then the state area, then the buttons. Back = Remove while
  checked, = Cancel while reading.
- **Paste screen** (`/home/paste`): a multi-line text field filling the
  screen, Paste and Continue. Continue writes `source.txt` and opens the
  import screen in `Reading`.
- Sizes: "512 KB", "2.4 MB" (1 decimal under 10 MB), from bytes, in the
  phone's language format later (English now).

### 4.6 Interfaces for tests

- `DocumentPicker` → `Future<PickedFile?> pick()`; real one uses
  `file_picker` with `allowedExtensions: [pdf, docx, txt]`.
- `DocumentReader` → `read(format, path, sink, cancel, onProgress)`; real one
  uses the extractors; a fake returns chosen results or errors.

## 5. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Picker, filtered | Unit test of the picker options; by hand on the Nord (Files, Downloads, Google Drive). |
| 2 | Name, size, type before reading | Widget tests of `Checked`; size format tests. |
| 3 | Too large, wrong type refused | `quickCheck` tests on real files: corpus PDF, DOCX, TXT; ST-07's renamed and broken files; a generated 50 MB and 50 MB + 1 file; 0 bytes; PNG; ZIP; `.doc` and a locked `.docx`. |
| 4 | Remove | Widget test: Remove and Back go Home; the folder is gone. |
| 5 | Paste | Widget tests: Continue hidden for blank text; title from the first line; real TXT reading of the written file. |
| 6 | Reading, Ready or the ST-07 message, Cancel | Controller tests with the fake reader for every result; real reading of corpus DOCX and TXT files on the PC (and PDF once the C++ tools are in); `integration_test` on the Nord: a corpus PDF to Ready, a locked PDF to "Protected file", Cancel on the largest PDF within 1 s, quick checks on a 50 MB file within 1 s. |
| 7 | Own copy, deleted when dropped | Store tests in a temp folder; controller tests check the folder after Remove, Cancel, Choose another file. |
| 8 | Section 6 checks, Android; iOS compiles | All above; ST-08 accessibility tests extended to the new screens; Home golden updated. iOS with the ST-08 check after 2027-01-01. |

## 6. CI

- `app.yml` also runs when the extraction packages change (their paths are
  added), since the app now depends on them. Linux only, as before.
- The PDFium download (GitHub) sometimes fails with HTTP 403; re-run the job
  (CLAUDE.md).
- Pushes are asked first and batched.

## 7. Dependencies

New in `app/`: `file_picker`, `path_provider`, `uuid`, `pdfium_flutter`,
the five `packages/` path packages; dev: `integration_test`. No change to
any package under `packages/`.

## 8. Risks

| Risk | What we do |
|---|---|
| The C++ tools install takes a while or fails | Until it works, PDF reading is tested on the phone and in CI; DOCX and TXT stay local. |
| `file_picker` gives a cache copy on Android (a second copy) | Move it into the import folder instead of copying again. |
| Cloud files are slow to arrive | The `Copying` state shows "Opening file..."; no time limit. |
| PDFium in the app grows the APK (~65 MB, Q6) | Accepted for testing; split per phone type at store time. |
| ST-07 wording drifts between core and the ARB | The ARB-equals-core test. |
| Picker filters differ by phone (some show all files) | The quick checks still refuse other types. |

## 9. Out of this plan

- The preview (ST-10), library (ST-18), statuses and retry (ST-20).
- Share to Shravya, several files, `.doc`, OCR.
