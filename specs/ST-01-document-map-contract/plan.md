# ST-01 · Document map and position model contract: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-11-29, including on-device extraction (spec section 9) |
| **Status** | Done, 2026-11-29 (plan approved; changes found while implementing are listed in tasks.md, Verification) |
| **Next** | [tasks.md](tasks.md) |
| **Toolchain** | Flutter 3.50.1, Dart 3.14.0 (installed locally) |

## 1. Approach in one paragraph

The contract lives in two forms that are tested against each other:

- **JSON Schema** files are the language-neutral source of truth. The backend (ST-21), whose stack isn't chosen yet, can use them as they are.
- A small **pure-Dart package** holds typed models, a **semantic validator** for the rules JSON Schema can't express (for example "this block's page exists"), and a **reference resolver** for scopes and saved positions.

The Flutter app (Epic B) depends on that package. The hand-written examples from the spec become test fixtures, so every acceptance criterion is checked by `dart test`.

## 2. Repository layout

```
contracts/                          language-neutral contract
  README.md                         what each file is, how to validate
  schemas/
    common.schema.json              shared definitions: IDs, versions, timestamps, enums
    document-manifest.schema.json   document info, pages, sections (no text)
    text-chunk.schema.json          blocks with text for a run of pages
    position.schema.json
    scope.schema.json
  examples/
    valid/
      pdf-sample/manifest.json  pdf-sample/text/0001.json
      docx-sample/...           txt-sample/...
      positions/*.json          scopes/*.json
    invalid/
      <case>.json               one broken file per case
      expected-errors.json      case → expected error code
    resolution-cases.json       worked examples (spec section 6)
packages/
  shravya_contracts/                pure Dart, no Flutter dependency
    lib/shravya_contracts.dart      public exports
    lib/src/models/                 manifest, page, section, block, text_chunk, position, scope
    lib/src/validation/             structural (JSON Schema) and semantic checks
    lib/src/resolution/             resolveScope, restorePosition
    test/
docs/decisions/
  0001-on-device-extraction.md      ADR for PRD Open Question 6
.github/workflows/contracts.yml     analyze and test on every push and PR
```

**Why `packages/`:** it stays separate from `app/`. The app, any Dart tooling, and later command-line extract and validate tools can all share it.

## 3. Key design choices

### 3.1 Splitting the map: manifest plus text chunks (spec 4.5)

To read one page without loading the whole document, the map is stored as two kinds of file:

- **Manifest** (one per document): document info, the page list and the section list. It contains no block text. For 1,000 pages it is about 50 KB.
- **Text chunks**: fixed runs of pages, **20 pages per chunk**. The chunk size is recorded in the manifest as `chunkPages`. Each chunk holds the full blocks for its pages.

Finding a page's chunk is simple arithmetic: `chunk = ceil(page / chunkPages)`. The files are named `text/0001.json`, `text/0002.json` and so on.

Each page entry in the manifest records `blockCount`. Together with block IDs (below), this lets consumers locate any block without opening other chunks.

### 3.2 Identifiers

| Thing | Format | Example | Note |
|---|---|---|---|
| Document ID | UUID v4 | `8f1c…` | Created on import. Never changes. |
| Fingerprint | `sha256:` followed by 64 hex characters | `sha256:9b2e…` | SHA-256 of the source file's bytes. |
| Block ID | `p<page>-b<index>` | `p42-b3` | The page is encoded in the ID, so the chunk can be found straight from a position. IDs aren't stable across extractions, as agreed in spec Q1. |
| Section ID | `s<ordinal>` | `s4` | Numbered in document order. |
| Schema version | `"major.minor"` | `"1.0"` | One field, `schemaVersion`, on every file. |
| Timestamps | RFC 3339, UTC | `2026-11-29T18:30:00Z` | |

### 3.3 Shapes (illustrative; the schemas are authoritative)

```jsonc
// manifest.json
{ "schemaVersion": "1.0", "documentId": "…", "fingerprint": "sha256:…",
  "source": { "fileName": "spec.pdf", "format": "pdf", "sizeBytes": 482113 },
  "title": "Q3 Product Spec", "language": "en-IN",
  "extractor": { "name": "shravya-pdf", "version": "0.1.0" },
  "createdAt": "…", "pageKind": "pdf", "chunkPages": 20,
  "totals": { "pages": 8, "sections": 3, "words": 2140 }, "hasSections": true,
  "pages": [ { "n": 1, "label": null, "hasText": true, "blockCount": 2 }, … ],
  "sections": [ { "id": "s1", "title": "Pricing", "level": 1, "parent": null,
                  "startBlock": "p5-b1", "startPage": 5 }, … ] }

// text/0001.json
{ "schemaVersion": "1.0", "documentId": "…", "chunk": 1, "firstPage": 1, "lastPage": 8,
  "blocks": [ { "id": "p5-b1", "kind": "heading", "text": "3. Pricing", "page": 5,
                "section": "s1", "role": "body", "continues": false }, … ] }

// position.json
{ "schemaVersion": "1.0", "documentId": "…", "fingerprint": "sha256:…",
  "block": "p5-b2", "offset": 0, "page": 5, "section": "s1",
  "timeOffsetMs": null, "updatedAt": "…" }

// scope.json (one of)
{ "schemaVersion": "1.0", "kind": "whole" }
{ "schemaVersion": "1.0", "kind": "startFrom", "target": { "type": "page", "page": 42 } }
{ "schemaVersion": "1.0", "kind": "startFrom", "target": { "type": "section", "section": "s3" } }
{ "schemaVersion": "1.0", "kind": "startFrom", "target": { "type": "block", "block": "p12-b4" } }
{ "schemaVersion": "1.0", "kind": "sectionOnly", "section": "s3" }
{ "schemaVersion": "1.0", "kind": "pageRange", "startPage": 10, "endPage": 25 }
```

Things that are derived and **never stored**: section end points, listening-time estimates, and a page's section.

### 3.4 Validation in two layers

| Layer | Tool | Catches |
|---|---|---|
| Structural | JSON Schema draft 2020-12, through the `json_schema` Dart package | Missing or extra fields, wrong types, enum values, ID patterns, section level 1 to 3, non-empty text, a known **major** version. |
| Semantic | Hand-written Dart checks | Pages run 1 to N with no gaps and match `totals.pages`; each block's page exists and its ID matches its page; each block's section exists; `blockCount` matches the chunk; blocks are in reading order; a section's start block exists and sits on `startPage`; a parent comes before its child and has a lower level; `hasSections` matches the section list; `startPage` is not after `endPage`; positions and scopes point at things that exist. |

Every failure carries a **stable error code** (for example `page.gap`, `block.unknownSection`, `scope.rangeReversed`), a path to the offending item, and a readable message. The invalid fixtures assert on the codes, not the wording.

**Version handling:** an unknown **major** version is rejected with `version.unsupportedMajor`. An unknown **minor** version is accepted, and unknown fields are ignored (spec section 7). The schemas therefore set `additionalProperties: true` on objects, and readers ignore extra keys. Strictness about missing required fields stays.

### 3.5 Dart models

- Immutable classes generated with `json_serializable`, with `build_runner` as a dev dependency. Generated `*.g.dart` files are committed, so consumers never need to run code generation.
- `Scope` is a sealed class (`WholeScope`, `StartFromScope`, `SectionOnlyScope`, `PageRangeScope`) with exhaustive `switch` support.
- **Round-trip test:** every valid example is parsed into models, serialised again, and must still pass the JSON Schema. This catches drift between the Dart models and the schemas.

### 3.6 Reference resolver (spec section 6)

These are pure functions with no I/O. A small `ChunkSource` interface supplies blocks for a page, so the resolver never loads the whole document.

```dart
ResolvedScope resolveScope(Manifest m, ChunkSource text, Scope s, {Position? saved});
// returns: start Position, optional end boundary (block id), skippedPages, containingSection
// throws ScopeError with a code and the valid range, for example "Enter a page from 1 to 120"

RestoredPosition restorePosition(Manifest m, ChunkSource text, Position p);
// returns: Position and a `moved` flag, with the step used (1 to 4, spec 6.3)
```

ST-13 (speech engine) and ST-17 (resume) will call these, not reimplement them.

**Sentence starts:** the contract can't check that an offset is at a sentence start, because sentence detection belongs to ST-13. The validator only checks that `0 <= offset <= text length in UTF-16 units`. The resolver always returns offset 0, which is always a sentence start.

### 3.7 ADR for Open Question 6

`docs/decisions/0001-on-device-extraction.md` records the context, the decision (extract on the device, behind an `Extractor` interface), the consequences, and the trigger to revisit it (ST-02 quality falls short on real PDFs). PRD section 18, Open Question 6, gets a one-line link to it. No other change to the PRD.

## 4. Test plan, mapped to the spec's acceptance criteria

| Spec acceptance criterion | Test |
|---|---|
| 1. Schemas cover sections 4 to 6 | A review checklist in the PR maps each spec requirement to a schema field or a semantic rule. |
| 2. Valid examples pass | `valid_examples_test.dart` runs every file under `examples/valid/` through structural and semantic validation and the round-trip check. |
| 3. Broken examples fail with clear errors | `invalid_examples_test.dart` runs every case in `examples/invalid/` and asserts the error code in `expected-errors.json`. It covers all 8 cases from the spec, plus extra cases found while writing the rules. |
| 4. Resolution worked examples | `resolution_test.dart` is driven by `resolution-cases.json`. It covers every row of the spec 6.2 table and steps 1 to 4 of 6.3, including the "moved" flag. |
| 5. Decision recorded | The ADR file exists and the PRD links to it (checked in review). |
| Performance (spec 4.5) | `scale_test.dart` generates a synthetic 1,000-page, 500,000-word map in memory. It checks that validation finishes in under 2 seconds on a dev machine, and that resolving page 900 touches only one chunk, using a counting `ChunkSource`. |

CI (`.github/workflows/contracts.yml`) runs `dart format --set-exit-if-changed`, `dart analyze` and `dart test` in `packages/shravya_contracts`.

## 5. Dependencies

| Package | Use | Kind |
|---|---|---|
| `json_annotation` | Model annotations | Runtime |
| `json_schema` | Structural validation | Runtime (the app validates maps it loads from disk) |
| `meta` | `@immutable` and similar | Runtime |
| `json_serializable`, `build_runner` | Code generation | Dev |
| `test`, `lints` | Tests and analysis | Dev |

There are no Flutter dependencies, so the package runs anywhere Dart runs.

## 6. Risks

| Risk | Mitigation |
|---|---|
| The JSON Schemas and Dart models drift apart | The round-trip test (3.5), plus the same fixtures used for both. |
| `json_schema` package support for draft 2020-12 has gaps | The schemas use only core keywords (`type`, `required`, `enum`, `pattern`, `oneOf`, `$ref`, `minimum`/`maximum`, `minLength`). If a keyword misbehaves, fall back to draft-07, which is equally expressive for these schemas. |
| 20 pages per chunk is the wrong size | It is a manifest field, not a constant, so it can be tuned in ST-02 without a schema change. |
| Encoding the page in block IDs breaks if a later extractor moves blocks between pages | Block IDs are not promised to be stable (spec Q1). The fingerprint check and spec 6.3 restore positions after re-extraction. |

## 7. Out of this plan

- Real PDF, DOCX and TXT source files, and extractors (ST-02 to ST-04). The examples here are hand-written maps, not extractor output.
- Where maps live on the phone, and the database (ST-09, ST-18).
- The API and the backend representation (ST-21 will reuse the JSON Schemas).
