# ST-01 · Document map and position model contract: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved) |
| **Plan** | [plan.md](plan.md) (approved 2026-11-29) |
| **Status** | Done, 2026-11-29. See [Verification](#verification) |

Work top to bottom. Each task ends with a **Check** that must pass before ticking it. Commit after each group (A, B, C…), with the message prefix `ST-01:`.

Paths are relative to the repo root. `pkg/` means `packages/shravya_contracts/`.

---

## A. Decision record and scaffolding

- [x] **A1. Write the ADR.** Create `docs/decisions/0001-on-device-extraction.md` with Context, Decision, Consequences and Revisit-when (plan 3.7). In `docs/PRD_v1.2.md`, Open Question 6, add one line: "Decided: on-device for MVP, see ADR 0001."
  - **Check:** both files render on GitHub, and the link resolves.
- [x] **A2. Create the Dart package.** Run `dart create -t package packages/shravya_contracts`. Remove the sample code. Set the SDK constraint to `^3.14.0`. Add the dependencies from plan section 5. Enable `package:lints/recommended.yaml` in `analysis_options.yaml`.
  - **Check:** `dart pub get` and `dart analyze` are clean, and `dart test` runs (0 tests is fine).
- [x] **A3. Create the contracts folder.** Create `contracts/README.md` (what each schema and example is, how to validate), plus empty folders `contracts/schemas/`, `contracts/examples/valid/` and `contracts/examples/invalid/`.
  - **Check:** the folder tree matches plan section 2.
- [x] **A4. Add CI.** Create `.github/workflows/contracts.yml`. It runs on push and PR when `contracts/**` or `packages/shravya_contracts/**` change, and runs `dart format --set-exit-if-changed .`, `dart analyze` and `dart test` in `pkg/` with Dart 3.14.
  - **Check:** the workflow file passes `actionlint` if available; otherwise it is checked on the first push.

## B. JSON Schemas

- [x] **B1. `common.schema.json`.** Definitions for: `schemaVersion` (pattern `^1\.\d+$`, so any major other than 1 fails structurally), `documentId` (UUID), `fingerprint` (`^sha256:[0-9a-f]{64}$`), `blockId` (`^p[1-9]\d*-b[1-9]\d*$`), `sectionId` (`^s[1-9]\d*$`), `pageNumber` (integer ≥ 1), `timestamp` (RFC 3339 `format` plus a pattern), and the enums `format`, `pageKind`, `blockKind` and `role`.
- [x] **B2. `document-manifest.schema.json`.** The manifest shape from plan 3.3: required fields, `pages[]` (`n`, `label`, `hasText`, `blockCount` ≥ 0), `sections[]` (`level` 1 to 3), `chunkPages` ≥ 1, and `totals`. Objects allow extra properties (plan 3.4).
- [x] **B3. `text-chunk.schema.json`.** The chunk shape: `chunk` ≥ 1, `firstPage`, `lastPage`, and `blocks[]` where `text` has `minLength: 1` and `pattern: \S`.
- [x] **B4. `position.schema.json`.** Position fields, with `offset` ≥ 0 and `timeOffsetMs` as an integer ≥ 0 or null.
- [x] **B5. `scope.schema.json`.** A `oneOf` on `kind`: `whole`, `startFrom` (target: a `oneOf` of page, section or block), `sectionOnly` and `pageRange`.
  - **Check for B1 to B5:** each schema is itself valid against the draft 2020-12 metaschema. A temporary test in `pkg/test/schema_meta_test.dart` loads each file through `json_schema`. Keep the test.

## C. Valid examples (hand-written)

- [x] **C1. PDF sample, `examples/valid/pdf-sample/`.** 8 pages:
  - Page 1: cover, label null.
  - Pages 2 and 3: preface, labels `i` and `ii`.
  - Pages 4 to 8: labels `1` to `5`.
  - Page 4 is image-only, a full-page diagram (`hasText: false`, `blockCount: 0`).
  - Chapter 1 starts on page 5 and has 1 sub-section. Chapter 2 starts on page 7.
  - One paragraph is split across pages 5 and 6, with `continues: true` on the first half.
  - A running header ("Q3 Product Spec") with `role: header` on pages 5 to 8, and page-number blocks with `role: pageNumber`.
  - `chunkPages: 20`, so there is one chunk, `text/0001.json`.
- [x] **C2. DOCX sample, `examples/valid/docx-sample/`.** About 5 approximate pages. Heading 1 and Heading 2 sections. One table as `tableRow` blocks. `pageKind: approximate`.
- [x] **C3. TXT sample, `examples/valid/txt-sample/`.** 3 virtual pages, no sections (`hasSections: false`, `sections: []`, every block's `section` null). `pageKind: virtual`.
- [x] **C4. A second-chunk sample.** Use a small variant manifest with `chunkPages: 2` over the 3-page TXT sample (`txt-sample-chunked/`), giving `text/0001.json` (pages 1 and 2) and `text/0002.json` (page 3), to prove chunk lookup.
- [x] **C5. Positions, `examples/valid/positions/`.** At least: start of the PDF document, mid-block in PDF Chapter 2 (non-zero offset), the TXT virtual page 2, and one position whose fingerprint differs from the PDF manifest (used in 6.3 tests).
- [x] **C6. Scopes, `examples/valid/scopes/`.** One file per kind and per `startFrom` target type (6 files).
  - **Check for C1 to C6:** each file passes its JSON Schema. Use a quick `dart run` script, or wait for the test in E1.

## D. Dart models

- [x] **D1. Manifest models.** `Manifest`, `SourceInfo`, `ExtractorInfo`, `Totals`, `PageInfo`, `Section` in `pkg/lib/src/models/`. Immutable, with `@JsonSerializable`.
- [x] **D2. Chunk models.** `TextChunk` and `Block`, with the enums `BlockKind` and `BlockRole` (role helper: `isSpoken` is `role == body`).
- [x] **D3. `Position`.**
- [x] **D4. `Scope` as a sealed class.** `WholeScope`, `StartFromScope` (with a sealed `ScopeTarget`: page, section or block), `SectionOnlyScope`, `PageRangeScope`. Write custom `fromJson`/`toJson` that switch on `kind`.
- [x] **D5. Code generation and exports.** Run `dart run build_runner build --delete-conflicting-outputs`, commit the `*.g.dart` files, and export the public API from `lib/shravya_contracts.dart`.
  - **Check for D1 to D5:** `dart analyze` is clean. A test parses every valid example into models without throwing.

## E. Validation

- [x] **E1. Structural validator.** `validateStructure(kind, json)` loads the bundled schemas and returns a list of `ContractError` (code, path, message). Map JSON Schema failures to codes. An unknown major version gives `version.unsupportedMajor`; anything else gives `schema.invalid`, carrying the schema's message.
  - **Note:** the schemas must be readable from Dart. Copy them into `pkg/lib/src/schemas/` as Dart string constants with a small generator script, `pkg/tool/embed_schemas.dart`, plus a test that fails if the embedded copy differs from `contracts/schemas/`.
- [x] **E2. Semantic validator.** `validateDocument(Manifest, List<TextChunk>)`, `validatePosition(Manifest, ChunkSource, Position)` and `validateScope(Manifest, Scope)`. Implement every rule in the plan 3.4 table, each with its own code:
  - `page.gap`, `page.countMismatch`
  - `block.unknownPage`, `block.idPageMismatch`, `block.unknownSection`, `block.order`, `block.countMismatch`
  - `section.startBlockMissing`, `section.startPageMismatch`, `section.parentOrder`, `section.parentLevel`, `section.hasSectionsMismatch`
  - `chunk.pageRange`
  - `position.unknownBlock`, `position.offsetRange`
  - `scope.pageOutOfRange`, `scope.rangeReversed`, `scope.unknownSection`, `scope.unknownBlock`
- [x] **E3. Valid-examples test.** `valid_examples_test.dart`: every file under `examples/valid/` passes both layers with no errors, and the round trip (parse, serialise, validate structurally) passes.
- [x] **E4. Invalid examples.** Write one file per case under `examples/invalid/` and list them in `expected-errors.json`. Cover at least the 8 spec cases:
  - page 0 → `schema.invalid`
  - page gap → `page.gap`
  - block on a missing page → `block.unknownPage`
  - block with an unknown section → `block.unknownSection`
  - section level 4 → `schema.invalid`
  - empty block → `schema.invalid`
  - major version 2 → `version.unsupportedMajor`
  - reversed page range → `scope.rangeReversed`

  Add one case for every other semantic code from E2.
- [x] **E5. Invalid-examples test.** `invalid_examples_test.dart` asserts that each case produces exactly its expected code (other codes may appear only if they are listed).
  - **Check for E1 to E5:** `dart test` is green, and every semantic code is covered by at least one invalid case. A test checks this by comparing the code list with `expected-errors.json`.

## F. Resolver

- [x] **F1. `ChunkSource`.** An interface with `Future<List<Block>> blocksForPage(int page)` and `Future<Block?> block(String id)`, plus an `InMemoryChunkSource` and a `CountingChunkSource` wrapper (for the scale test).
- [x] **F2. `resolveScope`.** Implement spec 6.1 and 6.2. It returns `ResolvedScope { start, endBlock?, skippedPages, containingSection }` and throws `ScopeError(code, validRange)`. The message for an out-of-range page is exactly "Enter a page from 1 to N".
- [x] **F3. `restorePosition`.** Implement spec 6.3, steps 1 to 4. It returns `RestoredPosition { position, moved, step }`.
- [x] **F4. Worked examples.** In `examples/resolution-cases.json`, each case gives a sample, an input (scope, or position plus saved state) and the expected result. Cover every row of the spec 6.2 table:
  - page target
  - image-only page skip (page 4 → page 5, `skippedPages: [4]`)
  - section target whose start is excluded
  - page in the middle of a section
  - each invalid input
  - exclusions inside a range

  And every step of 6.3: same block, page fallback, section fallback, start fallback, each with the correct `moved` flag.
- [x] **F5. Resolution test.** `resolution_test.dart` runs every case in F4.
  - **Check for F1 to F5:** `dart test` is green.

## G. Scale

- [x] **G1. Scale test.** `scale_test.dart` generates a 1,000-page, 500,000-word manifest and chunks in memory (`chunkPages: 20`). Checks:
  - (a) semantic validation finishes in under 2 seconds;
  - (b) `resolveScope(startFrom page 900)` through `CountingChunkSource` reads only chunk 45;
  - (c) the serialised manifest is under 100 KB.
  - **Check:** `dart test` is green. Record the timings in the PR description.

## H. Finish

- [x] **H1. Coverage checklist.** Add a table to `contracts/README.md` mapping each requirement in spec sections 4 to 7 to the schema field or semantic rule code that enforces it (plan section 4, acceptance criterion 1).
- [x] **H2. Full local run.** In `pkg/`, run `dart format --set-exit-if-changed .`, `dart analyze` and `dart test`.
  - **Check:** all green.
- [x] **H3. Verify against the spec.** Walk through spec section 8, acceptance criteria 1 to 5, and tick each one with evidence (test name or file).
- [x] **H4. Close out.** Set ST-01 to **Done** in `docs/story.md` and in the spec and plan headers. Open a PR for review, or push to `main` if you prefer.

---

## Verification

Local run on 2026-11-29 in `packages/shravya_contracts`: format clean, analyze clean (`--fatal-infos`), **112 tests passed**.

| Spec acceptance criterion | Evidence |
|---|---|
| 1. Schemas cover sections 4 to 7 | `contracts/schemas/*.schema.json`. The requirement-to-rule table in [contracts/README.md](../../contracts/README.md#coverage-spec-requirement-to-enforcement) |
| 2. Valid examples pass | `valid_examples_test.dart`: the PDF, DOCX, TXT and two-chunk TXT samples, 4 positions and 6 scopes pass structural and semantic checks and the model round trip |
| 3. Broken examples fail clearly | `invalid_examples_test.dart`: 26 cases, covering all 8 from the spec plus one for every semantic code (a test enforces that) |
| 4. Resolution worked examples | `resolution_test.dart` driven by `contracts/examples/resolution-cases.json`: 21 scope cases (every row of 6.2) and 6 restore cases (steps 1 to 4 of 6.3, with `moved`) |
| 5. Decision recorded | [ADR 0001](../../docs/decisions/0001-on-device-extraction.md), linked from PRD Open Question 6 |
| Performance (spec 4.5) | `scale_test.dart`: validation of 1,000 pages took **37 ms**, the manifest is **57.7 KB**, and page 900 reads only chunk 45 |

### Changes from the plan, found while implementing

- **3 extra semantic rules** that the spec requires but the plan's list missed: `block.wrongSection` (spec 4.3, deepest section), `position.excludedBlock` (spec 5) and `position.pageSectionMismatch` (spec 5).
- **`restorePosition` takes an optional `previous` map.** Spec 6.3 step 1 needs the block's old text, which a position doesn't store. Without the previous map, a changed document starts at step 2.
- **`scope.nothingToPlay`** is a resolver error, not a validation code. A scope can be valid but contain only excluded text (for example a references-only section).
- **C4 uses `chunkPages: 2`.** Over a 3-page sample, 3 would give only one chunk.
- **A `.gitattributes` file** forces LF line endings so `dart format` gives the same result on Windows and in CI.

## Estimated size

| Group | Effort |
|---|---|
| A | Small |
| B | Medium |
| C | Medium (the hand-written fixtures are the slow part) |
| D | Small |
| E | Medium to large |
| F | Medium |
| G | Small |
| H | Small |
