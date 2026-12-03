# shravya_extract_core

The shared part of Shravya's document extraction. The PDF extractor
(`shravya_extract`), the DOCX extractor (`shravya_extract_docx`) and the TXT
extractor (`shravya_extract_txt`) are all built on it. Pure Dart, no native code, no network.

It was split out of `shravya_extract` in ST-03 (task A). The PDF output did
not change: `shravya_extract` re-exports this package, so code that imports
it keeps working.

## What is in it

| Library | Contents |
|---|---|
| `shravya_extract_core.dart` | The `Extractor` interface, `ExtractionInput`, `ExtractionOptions`, `ExtractionResult`, `ExtractionSink`, `ExtractionException` and the error codes in `ExtractionErrors`. `IsolateExtractor`, which runs any extractor in one background isolate. `CancelToken`. Chunking into 20-page chunks (`ChunkAssembler`). The file fingerprint (SHA-256). Text helpers: normalisation, language detection, and the sentence-end rule (`sentenceEnds`, shared by DOCX and TXT since ST-04). **Sections (ST-05):** extractors mark the block that starts a section (`SectionStart` on a `PendingBlock`), and `ChunkAssembler`'s `SectionTracker` turns the marks into ST-01 sections as chunks are sent, giving every block its section; nothing sent ever changes. `sectionNumbering` and `isChapterLine` read numbering; `OutlineMarker` matches a PDF outline to blocks; `HeadingDetector` finds PDF headings from font size, weight and numbering (pure Dart, so it tests without PDFium). **Cleanup (ST-06):** `MarginClassifier` gives repeating text in the top and bottom 12% of a page the role `header` or `footer`, and a lone page number the role `pageNumber`; `isPageNumber` knows the usual forms ("12", "xii", "Page 3 of 10", "- 4 -", "पृष्ठ 5"); `joinLines` and `joinAcrossPages` join words split by a line-end hyphen; `ChunkAssembler` gives the blocks of a References, Bibliography, Works Cited or Literature Cited section the role `reference`. Roles can change only while blocks are pending, so nothing sent ever changes. **File checks (ST-07):** `ChunkAssembler` marks each page `text`, `pictureOnly` or `blank` (map schema 1.1, `PageInfo.content`) once its roles are final, and counts readable words (body and reference roles only). `assess()` (and `ExtractionResult.verdict`) gives the verdict: `readable`, `empty`, `scanned` or `unreadableText`, with the picture-only and blank pages listed. `messageFor(code)` and `messageForVerdict(verdict)` give the user's message (stable key, title, what happened, what to do; English for now). `sniffFormat(path)` says what a file really is from its first bytes (PDF, Word, another ZIP, old `.doc`, picture or text), whatever it is called. |
| `corpus.dart` | Scoring for the corpus reports: text completeness and reading order against hand-checked passages (spec section 6 of ST-02, ST-03 and ST-04), section lists against `corpus/sections/` (`scoreSections`, `SectionReport`, ST-05), and cleanup against `corpus/cleanup/` (`CleanupReport`, ST-06). |
| `testing.dart` | Test helpers: a fake extractor and a sink that records what it gets. **ST-07:** broken copies of real files (`brokenCopies`, `brokenDocxCopies`), a small ZIP reader and writer, and the fuzz check (`fuzzCopies`, `fuzzCopy`, `runFuzz`: damaged copies through `IsolateExtractor`, each within 10 s; a failure prints its seed and copy number). |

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
  `sink.complete(manifest)` is called. On an error or a cancel,
  `sink.abort()` is called and an `ExtractionException` is thrown.
- Error codes (`ExtractionErrors.all`): `pdf.*` and `docx.*` (`encrypted`,
  `corrupted`, `unsupported`, `tooLarge`), `docx.legacyDoc` (an old `.doc`),
  `txt.*` (`encoding`, `unsupported`, `tooLarge`), `extract.cancelled`, and
  `extract.internal` for bugs. Every code but `extract.cancelled` has a
  message (`messageFor`).
- `result.verdict` says whether there is anything to read; see above.
  `result.report` gives readable words and characters, pictures, unmapped
  characters, pages without text and the elapsed time.
- `IsolateExtractor` takes a top-level factory function, because the
  extractor is created inside the worker isolate. Jobs run one at a time, in
  the order they were started. A cancel is seen within 1 second.

```dart
Extractor docxFactory() => const DocxExtractor();

final runner = IsolateExtractor(docxFactory);
final result = await runner.extract(input, sink, cancel: CancelToken());
await runner.close();
```

## Checks

From `packages/shravya_extract_core`:

```sh
dart pub get
dart format --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```

CI (`.github/workflows/extract.yml`, job `core`) runs these on Linux and
Windows. The no-network step checks this package too.
