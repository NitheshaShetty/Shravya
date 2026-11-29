# Shravya contracts

The language-neutral data contract for Shravya's document map, positions and scopes. It is defined in [ST-01](../specs/ST-01-document-map-contract/spec.md).

| Path | What it is |
|---|---|
| `schemas/common.schema.json` | Shared definitions: IDs, versions, timestamps, enums |
| `schemas/document-manifest.schema.json` | A document's info, pages and sections. Contains no text. |
| `schemas/text-chunk.schema.json` | The text blocks for a run of pages (`chunkPages` pages per chunk) |
| `schemas/position.schema.json` | One point in a document |
| `schemas/scope.schema.json` | What part of a document to play |
| `examples/valid/` | Hand-written samples that must pass validation |
| `examples/invalid/` | Broken samples, each listed in `expected-errors.json` with the error code it must produce |
| `examples/resolution-cases.json` | Worked examples of scope resolution and position restore |

## How validation works

1. **Structural:** JSON Schema (draft 2020-12) checks shape, types, enums and ID patterns.
2. **Semantic:** the Dart package [`packages/shravya_contracts`](../packages/shravya_contracts) checks cross-references that a schema can't express, for example that a block's page exists or that pages have no gaps.

Run everything:

```powershell
cd packages/shravya_contracts; dart test
```

The schemas here are the source of truth. The Dart package embeds a copy, and a test fails if the two drift apart. After editing a schema, run:

```powershell
cd packages/shravya_contracts; dart run tool/embed_schemas.dart
```
