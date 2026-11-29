# ADR 0001: Extract text and speak on the device for the MVP

- **Status:** Accepted, 2026-11-29
- **Answers:** PRD v1.2, Open Question 6
- **Related:** [ST-01 spec, section 9](../../specs/ST-01-document-map-contract/spec.md#9-decision-needed-where-extraction-runs-prd-open-question-6)

## Context

The MVP has to turn a PDF, DOCX or TXT into a document map (pages, sections and text blocks) and then read it aloud. Both steps could run on the phone or on a server.

The PRD asks us to prefer native processing and to keep uploads to a minimum (section 10), to keep costs low (section 5, goal 7), and to use native TTS as the main speech engine (section 8.5).

## Decision

For the MVP, **text extraction and speech both run on the device.**

- Extraction sits behind an `Extractor` interface that produces the shared document map (ST-01). A server extractor can implement the same interface later.
- Speech uses the platform's native TTS engine (ST-13).

## Consequences

**Good**
- Documents never leave the phone in the MVP, so there is nothing to disclose about uploads.
- Import, preview and listening all work offline.
- No server compute cost per document.
- The app slice (Epic B) can ship before the backend (Epic C).

**Bad, or to watch**
- PDF extraction quality depends on the PDF libraries available to Flutter. Complex layouts (multiple columns, tables) are the main risk.
- Large files are limited by phone memory, so extraction must stream page by page.
- Each extractor improvement needs an app release, not just a server deploy.

## Revisit when

- ST-02 shows that on-device extraction is not good enough on our set of real, messy PDFs. If so, add a server extractor for difficult files, as an opt-in with clear disclosure.
- OCR for scanned PDFs is planned (a future phase). OCR is likely to be server-side.
- Cloud or AI voices with stored audio arrive (Phase 3). That changes audio generation, not extraction.
