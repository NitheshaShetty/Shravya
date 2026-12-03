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

## Coverage: spec requirement to enforcement

**S** means a JSON Schema rule. A `code` means a semantic check with that error code. **Resolver** means the behaviour is implemented and tested in `resolution_test.dart`. **Not checkable** means the rule belongs to whoever writes the data (an extractor or the speech engine) and can't be verified from the data alone.

### Document map (spec 4.1)

| Requirement | Enforced by |
|---|---|
| Schema version on every file | S: `schemaVersion` required. Unknown major: `version.unsupportedMajor` |
| Document ID, fingerprint, source, extractor, created at | S: required, with patterns for UUID v4, `sha256:` + 64 hex, and RFC 3339 UTC |
| Title | S: non-empty. How it is derived is not checkable (extractor) |
| Language as BCP 47, or `unknown` | S: pattern |
| Totals: pages | `page.countMismatch` |
| Totals: sections; has sections | `section.hasSectionsMismatch` |
| Page kind is one value for the whole document | S: a single `pageKind` enum on the manifest |

### Pages (spec 4.2)

| Requirement | Enforced by |
|---|---|
| Numbered 1 to N, no gaps | S: `n` ≥ 1. `page.gap` |
| Printed label or none | S: string or null |
| Has text: false for pages with no blocks | `block.countMismatch` (a page without text must hold 0 blocks) |
| Content (1.1, optional): `text`, `pictureOnly` or `blank` | S: enum. `page.contentMismatch` (`text` needs a block on the page). `page_content_test.dart` |
| Each page's blocks, contiguous and in reading order | `block.countMismatch`, `block.order` |

### Blocks (spec 4.3)

| Requirement | Enforced by |
|---|---|
| Reading order | `block.order` |
| Unique ID | `block.order`: IDs are `p<page>-b<index>` and indexes must run 1, 2, 3… per page |
| Kind and role enums | S |
| Text is not empty | S: `minLength` 1 and at least one non-space character |
| Exactly one page, and it exists | S: one `page` field. `block.unknownPage`, `block.idPageMismatch` |
| Section exists, or none | `block.unknownSection` |
| Section is the deepest one containing the block | `block.wrongSection` |
| Roles other than `body` are excluded from speech | `Block.isSpoken`, used by the resolver |
| `continues` flag | S: boolean. Setting it correctly is not checkable (extractor) |
| A paragraph crossing pages is split in two | Not checkable (extractor). The format allows nothing else: one block, one page |

### Sections (spec 4.4)

| Requirement | Enforced by |
|---|---|
| Level 1 to 3 | S |
| Parent listed first, with a lower level | `section.parentOrder`, `section.parentLevel` |
| Start block exists, on the start page | `section.startBlockMissing`, `section.startPageMismatch` |
| End is derived, never stored | No end field exists. Resolver: next section at the same or a higher level |
| Start block is a heading where one exists | Not checkable (extractor) |

### Size (spec 4.5)

| Requirement | Enforced by |
|---|---|
| At least 1,000 pages and 500,000 words | `scale_test.dart`: validation in milliseconds, manifest about 58 KB |
| Read a page without loading the whole document | Manifest and chunk split, with `chunkPages`. `chunk.pageRange`. `scale_test.dart` shows page 900 reads only chunk 45 |

### Position (spec 5)

| Requirement | Enforced by |
|---|---|
| All fields present | S |
| Block exists | `position.unknownBlock` |
| Offset in UTF-16 units, within the block | S: ≥ 0. `position.offsetRange` (Dart string length is UTF-16) |
| Page and section are the block's | `position.pageSectionMismatch` (when fingerprints match) |
| Time offset optional | S: integer ≥ 0, or null |
| Never on an excluded block | `position.excludedBlock`. The resolver always lands on a spoken block |
| Always at a sentence start | Not checkable (speech engine, ST-13). The resolver returns offset 0 or keeps a saved offset |

### Scope and resolution (spec 6)

| Requirement | Enforced by |
|---|---|
| Four kinds, and three start-from target types | S: `oneOf`. Dart sealed classes |
| Page outside 1 to N | `scope.pageOutOfRange`, with the message "Enter a page from 1 to N" |
| Start page after end page | `scope.rangeReversed` |
| Unknown section or block | `scope.unknownSection`, `scope.unknownBlock` |
| Rules for page, section, mid-section and excluded content | Resolver, `resolution-cases.json` |
| Image-only page skipped and reported | Resolver: `skippedPages` |
| Nothing spoken in a section or range | Resolver: `ScopeError` with code `scope.nothingToPlay` |
| Restore after re-extraction, steps 1 to 4, with the `moved` flag | Resolver: `restorePosition` (step 1 needs the previous map when fingerprints differ) |

### Versioning (spec 7)

| Requirement | Enforced by |
|---|---|
| Unknown minor version accepted, extra fields ignored | Objects allow extra properties. `schema_test.dart` |
| Unknown major version refused | `version.unsupportedMajor` |
