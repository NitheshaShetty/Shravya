# shravya_extract

On-device document extraction for Shravya. It turns a PDF into an ST-01
document map (`shravya_contracts`): a manifest plus text chunks of 20 pages,
with blocks in reading order, page labels and headings.

- **Engine:** PDFium, through `pdfium_dart`. It is the same engine on Android,
  iOS and desktop, so results match on every platform (ADR 0001).
- **No network.** The package never makes network calls. A CI step fails if
  network code or a network package appears.
- **Off the UI thread.** `IsolateExtractor` runs all PDFium and layout work in
  one background isolate.
- **Version:** the extractor version is in `pdfExtractorVersion` and recorded
  in every manifest.

Spec, plan and tasks: `specs/ST-02-pdf-extraction/`.

The `Extractor` interface, `IsolateExtractor`, chunking and the text helpers
live in `shravya_extract_core` (split out in ST-03) and are shared with the
DOCX extractor, `shravya_extract_docx`. This package re-exports the core, so
importing `package:shravya_extract/shravya_extract.dart` still gives you
everything below.

## Sections (ST-05)

A PDF with a usable outline (2 or more bookmarks pointing into it) gets one
section per outline entry at depths 1 to 3, on the entry's page. Otherwise
headings are detected from font size, weight and numbering, learned on the
first 20 pages (still pending at that point, so nothing sent changes).
Running headers, contents lines, captions, page numbers, table and figure
text, and the title and author lines are left out. `PdfExtractionResult`
says how (`sectionSource`) and whether marking stopped on an error
(`sectionsFailed`). Tuning notes: `corpus/results/sections-tuning.md`.

## Cleanup (ST-06)

Blocks that should not be read aloud get a role; nothing is deleted, and the
player decides what to skip (ST-01 4.3).

- **Headers and footers:** text in the top or bottom 12% of the page that
  repeats on at least 3 pages and on at least half of its stretch (odd and
  even pages are also counted apart), or a page number joined to a title
  ("Saving files | 103"). Judged a whole chunk at a time, before it is sent.
- **Page numbers:** a lone page number in the margin, when it is the only
  lone number there (so footnote markers stay body).
- **Headings:** a section heading stays body. A detected heading that turns
  out to be a repeating footer becomes a footer (slide footers).
- **Hyphens:** "docu-" + "ment" gives "document"; a capital or digit after
  the hyphen, or a single letter before it, keeps it ("non-English",
  "COVID-19", "e-mail"). Also across a page break: the rest of the word moves
  back to the first page.
- **References:** the blocks of a References or Bibliography section get
  `role: reference`.

Tuning notes: `corpus/results/cleanup-tuning.md`.

## File checks (ST-07)

- **Pictures:** a page with an image (also inside a form object, one level
  deep) or more than 20 path objects (a drawing, not a rule or a border)
  holds pictures. A page with pictures and no readable text is
  `pictureOnly`; with neither, `blank`. Page numbers and headers don't count
  as readable text, so scanned pages with printed numbers are still
  picture-only.
- **Verdict:** mostly picture-only pages (80% or more) is `scanned`; letters
  that can't be mapped to text (over 20%, at least 50) is `unreadableText`.
- **Damaged files:** a page PDFium can't load is read as empty, so the
  other pages are still read. A PDF with only an owner password (copying
  not allowed) reads normally.

## Interface

```dart
abstract interface class Extractor {
  Future<ExtractionResult> extract(
    ExtractionInput input,      // path, fileName, documentId
    ExtractionSink sink, {      // addChunk, complete, abort
    ExtractionOptions options,  // maxBytes, maxPages, chunkPages, validateOutput
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  });
}
```

- Chunks go to `sink.addChunk` in order, as soon as each one is ready. Then
  `sink.complete(manifest)` is called. On an error or cancel, `sink.abort()`
  is called and an `ExtractionException` is thrown.
- Error codes are in `ExtractionErrors`: `pdf.encrypted`, `pdf.corrupted`,
  `pdf.unsupported`, `pdf.tooLarge`, `extract.cancelled`, and
  `extract.internal` for bugs. (The `docx.*` codes there belong to the DOCX
  extractor.)
- `ExtractionResult.verdict` says whether there is anything to read
  (`readable`, `empty`, `scanned`, `unreadableText`), and `report` gives
  readable words, pages with pictures, unmapped characters, pages without
  text and the elapsed time.
- Progress is reported once per page. A cancel is seen within 1 second.

### Usage

```dart
// Top level, because it runs inside the worker isolate.
Extractor pdfFactory() => const PdfExtractor();

final runner = IsolateExtractor(pdfFactory);
final cancel = CancelToken();

final result = await runner.extract(
  ExtractionInput(path: path, fileName: 'report.pdf', documentId: uuid),
  mySink,
  cancel: cancel,
  onProgress: (p) => print(p), // "page 3 of 120"
);

await runner.close(); // when the app no longer needs it
```

Jobs run one at a time, in the order they were started, because PDFium is not
thread-safe.

## Setup

- **Dart SDK** 3.14 or newer.
- `pdfium_dart` compiles a small native helper when it builds:
  - **Windows:** needs Visual Studio Build Tools with the **"Desktop
    development with C++"** workload. Without it, `dart test` fails to build,
    and the tests can only run in CI.
  - **Linux and macOS:** the system compiler is enough.
  - **Android and iOS (Flutter apps):** add `pdfium_flutter` to the app. It
    packages PDFium into the app build. This package doesn't need it.
- The encrypted-PDF test needs `qpdf` to make its fixture. Without it, that
  test is skipped. The Linux CI job installs it.

## Checks

From `packages/shravya_extract`:

```sh
dart pub get
dart format --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```

CI (`.github/workflows/extract.yml`) runs these on Linux and macOS. The macOS
run uses the Apple build of PDFium, standing in for iOS.

`.github/workflows/pdf-linux.yml`, started by hand, runs only the Linux
checks: the tests, the corpus report and the fuzz check (ST-07: 200 damaged
copies, `dart test -P fuzz`). It costs far fewer Actions minutes than the
full run.

## Corpus report

The quality report checks the extractor against hand-checked ground truth for
the PDFs in `corpus/pdf`, using the thresholds in spec section 6.

```sh
dart run tool/corpus_report.dart
```

- The report goes to `corpus/results/report.md`. The extracted text of each
  checked page goes to `corpus/results/extracted/`.
- Your own PDFs can go in `corpus/local`, which git ignores. They are
  reported to `corpus/local/report.md` and never leave your machine.
- `dart run tool/draft_ground_truth.dart` drafts ground truth (with
  `pdftotext` from poppler) for PDFs that have none yet. Check every draft
  against the page images before you commit it.
- CI runs the report on Linux and macOS, uploads the Linux one as the
  `corpus-report` artifact, and fails if the macOS text differs from Linux on
  any page.
- The tuning history is in `corpus/results/tuning.md`.

## Benchmark on a phone

`tools/extract_bench` is a Flutter app that runs this extractor on 6 PDFs (and
the DOCX extractor on 4 DOCX files) in a release build. It measures time to the first chunk, total time and peak
memory, as the median of 3 runs. See `tools/extract_bench/README.md`.
Results go in `corpus/results/performance.md`.
