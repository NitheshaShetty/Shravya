# ST-07 · Empty, image-only and corrupted files: Spec

| | |
|---|---|
| **Story** | [ST-07](../../docs/story.md#st-07--empty-image-only-and-corrupted-file-detection) |
| **PRD** | 8.2 ("Detect corrupted files", "Provide understandable errors"), 8.3 ("Detect empty documents", "Detect documents containing primarily images", "Detect unsupported formatting"), 8.7.1 (edge case: image-only page) |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md) (the document map), [ST-02](../ST-02-pdf-extraction/spec.md), [ST-03](../ST-03-docx-extraction/spec.md), [ST-04](../ST-04-txt-extraction/spec.md), [ST-06](../ST-06-text-cleanup/spec.md) (roles). All Done. |
| **Used by** | ST-09 (import screen shows the messages), ST-10 (preview), ST-11 and ST-13 (skip pages with no readable text) |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | plan.md, after approval |

## 1. Why

The user should never meet silence, a crash, or a document that plays
nothing. Today the extractors already stop with an error code, or finish with
a flag, and ST-02, ST-03 and ST-04 left the wording to this story. What is
missing:

- **No words for the user.** Codes such as `docx.corrupted` exist, but nothing
  turns them into a message.
- **"Empty" is not defined.** A PDF whose only text is a page number counts as
  having text, and would play nothing useful.
- **The scanned check counts any text.** A scanned PDF with a page number in
  its text layer on every page is not caught. ST-06 can now tell page numbers
  and running headers from real text.
- **Image-only pages are not told apart.** A page with a picture and only a
  page number has `hasText: true`, so playback would stop on it. A page with
  no text at all could be a picture or a blank page; we can't say which.
- **Not proven on broken files.** There are tests for random bytes, cut-off
  files and passwords, but not for the many other ways a file can be damaged.
  A damaged file must never end in a crash, a hang or `extract.internal`.

## 2. Scope

**In scope**
1. **One verdict for each finished extraction** (4.1): readable, empty,
   scanned (or pictures only), or unreadable text, plus the list of pages with
   nothing to read.
2. **Pages marked** with whether they hold readable text, a picture only, or
   nothing (4.2, Q2).
3. **Messages:** for every error code and every verdict, a short title, one
   sentence on what happened, and one on what to do (4.3).
4. **Broken files:** every damaged, protected or mislabelled file ends in a
   specific error code, quickly, without a crash (4.4, 4.5).
5. **The wrong file type** inside a file (a PDF named `.docx`, an old Word
   `.doc` renamed to `.docx`) is recognised (4.6, Q3).

**Out of scope**

| Item | Where |
|---|---|
| Reading text from pictures (OCR) | Future phase (PRD 8.2, 13) |
| Asking for a password and opening a protected file | Future; the message tells the user how to remove it |
| The import screen, file picker and size check on screen | ST-09 (uses these messages) |
| Skipping pages during playback | ST-11, ST-13 (use the page marks) |
| Repairing damaged files | Not planned |
| Translating the messages | Later; each message has a key so it can be translated (Q4) |

## 3. Terms

| Term | Meaning |
|---|---|
| **Readable text** | Text in blocks whose role is `body` or `reference`: text meant to be read. Running headers, footers and page numbers (ST-06) do not count. |
| **Readable word** | A word of readable text. |
| **Picture-only page** | A page with no readable text but at least one picture. |
| **Blank page** | A page with no readable text and no picture. |
| **Scanned document** | A document that is mostly pictures of pages, with little or no readable text. |
| **Verdict** | The one-word result of checking a finished extraction (4.1). |

## 4. Requirements

### 4.1 Verdict

A pure Dart check in the core runs on every finished extraction. The first
rule that matches gives the verdict:

| Verdict | Rule | What the app does |
|---|---|---|
| `empty` | No readable words, and no pictures | Shows the message; nothing to play. |
| `scanned` | PDF: at least 80% of pages have no readable text. DOCX: pictures, and fewer than 20 readable words. | Shows the message (Q1). |
| `unreadableText` | PDF: more than 20% of the characters on the pages with text have no letter mapping (fonts that hide their letters), so most words would come out broken. | Shows the message; nothing to play. |
| `readable` | Everything else. | Continues. If some pages have no readable text, lists them ("Pages 4 and 9 have no text to read; they will be skipped"). |

The existing `likelyScanned` flag (any text) is replaced by this check, which
counts readable text only.

### 4.2 Page marks (Q2)

Every page in the map says which of these it is: **text** (has readable text),
**picture only** or **blank**.

- PDF: pictures are found from the page's objects (PDFium).
- DOCX: from the pictures placed on each estimated page.
- TXT: pages are text or blank.

Nothing else in the map changes; blocks keep their text and roles.

### 4.3 Messages

Every error code (ST-02, ST-03, ST-04) and every verdict has a message with:
- a **key** (for example `error.pdf.encrypted`), for translation later;
- a **title** of a few words;
- **what happened**, in one plain sentence;
- **what to do**, in one plain sentence, where the user can do something.

The messages say nothing about how the app works inside (no "PDFium", "ZIP",
"XML", "encoding"). They name the file type the user knows ("this PDF",
"this Word file", "this text file"). First wording, for your review in the
plan:

| Case | Title | What happened / what to do |
|---|---|---|
| Password (PDF, Word) | Protected file | This file is locked with a password. Open it in another app, remove the password, and try again. |
| Damaged | Can't open this file | This file seems damaged or incomplete. Try downloading it again, or open it in another app and save a new copy. |
| Old Word file (.doc) | Old Word format | This is an older Word file (.doc). Open it in Word or Google Docs and save it as .docx. |
| Unsupported PDF (form-only, unusual security) | Can't read this PDF | This kind of PDF isn't supported yet. If you can, save it again as a normal PDF. |
| Text file not text | Not a text file | This file doesn't contain plain text. |
| Text encoding unknown | Can't read the characters | The characters in this file couldn't be read. Save it again as UTF-8 text. |
| Too large (size or pages) | File too large | This file is too large. The limit is 50 MB and 2,000 pages. |
| Empty | Nothing to read | This document has no text. |
| Scanned | Scanned document | This looks like a scanned document or pictures of pages. Reading text from pictures isn't supported yet. |
| Unreadable text | Can't read the text | The text in this PDF is stored in a way that can't be read. Try another copy of the document. |
| Internal fault | Something went wrong | The app couldn't read this file. Please try again; if it keeps happening, report it. |
| Cancelled | (no message) | |

### 4.4 Broken and protected files

Every file below ends in the listed outcome, within 10 seconds, without a
crash, and never as `extract.internal`:

| File | Outcome |
|---|---|
| Zero bytes, any type | `empty` (TXT) or "damaged" (PDF, DOCX) |
| Random bytes, any type | damaged (TXT: not a text file) |
| Cut off at 10%, 50% or 90% of its length | damaged, or `readable` with the pages that survived (PDF can often recover) |
| Damaged in the middle (bytes changed) | damaged, or `readable` |
| PDF with a password to open | protected |
| PDF with only an owner password (no password to open, copying restricted) | **reads normally**: the user may listen to it |
| Word file with a password | protected |
| ZIP that isn't a Word file; Word file missing its main part; broken XML inside | damaged |
| Very deep nesting or a "zip bomb" (huge when unpacked) | damaged or too large, without running out of memory. Very deep nesting may also be read normally (decided 2026-12-03, G2: the reader does not recurse, so nothing runs out) |

### 4.5 Damaged copies of real files (fuzz check)

Many damaged copies of real corpus files (bytes changed, removed or cut off at
random) are extracted. Each must end in a success or one of the error codes
above, within the time limit, without a crash. Any `extract.internal` is a bug
to fix in this story.

### 4.6 The wrong file type inside (Q3)

The first bytes of a file say what it really is:
- a PDF, a Word file (`.docx`), an old Word file (`.doc`, also used for
  password-protected `.docx`), a picture or another ZIP file;
- anything else is treated as text.

A helper in the core gives this answer, for ST-09 to use before choosing the
extractor.

## 5. Edge cases

| Case | Expected |
|---|---|
| A PDF whose only text is a page number on each page, over pictures | `scanned`; every page picture-only |
| A text PDF with 3 picture pages in the middle | `readable`; those 3 pages marked picture-only and listed |
| A PDF with blank pages between chapters | `readable`; the blank pages marked blank, not listed as a problem |
| A PDF with a scanned cover and text after | `readable`; page 1 picture-only |
| A PDF that is 70% scanned and 30% text | `readable`, with the picture pages listed |
| A DOCX with one picture and a caption of 5 words | `scanned` (fewer than 20 readable words) |
| A TXT file of only spaces and blank lines | `empty` |
| A Word file with only a table of numbers | `readable` |
| A document whose only text is a references list | `readable` (references are readable text) |
| A PDF form whose fields hold the text | as today: field text is not read (ST-02); likely `empty` or `scanned` |

## 6. Quality corpus and acceptance thresholds

**Corpus**
- **Broken files**, made by a script from corpus files, one set per format:
  all the cases in 4.4 (password files made with qpdf for PDF; an encrypted
  Word file already exists as a test fixture).
- **Verdict files:** the existing corpus (all must be `readable`; the scanned
  NASA index must be `scanned`), plus generated files: blank PDF, picture-only
  PDF, text PDF with picture pages, picture-only Word file, empty Word file,
  empty and blank-only text files.
- **Fuzz:** at least 200 damaged copies per format, made from 3 corpus files
  each, with a fixed random seed so a failure can be repeated.

| Measure | Threshold |
|---|---|
| Broken files with the expected outcome | 100% |
| Fuzz copies ending in success or a known error code | 100%; no crash, no hang, no `extract.internal` |
| Time for any broken or fuzz file | ≤ 10 s on the PC (each) |
| Verdicts as expected on the verdict files | 100% |
| Corpus files wrongly called `empty`, `scanned` or `unreadableText` | 0 |
| Page marks as expected on the generated files | 100% |
| Every error code and verdict has a message with key, title and text | 100% |
| Performance (ST-02 to ST-06 budgets) | Still met; whole-document time up by at most 5% |

## 7. Errors

This story adds no new failure, except, possibly, a code for the old Word
format (`docx.legacyDoc`), as Q3 decided. It gives every existing
code a message (4.3).

## 8. Acceptance criteria

1. Corrupted and password-protected PDF and Word files give a specific,
   understandable message (4.3, 4.4).
2. A document with no readable text is reported as empty (4.1).
3. A mostly-picture PDF (or picture-only Word file) is reported as "scanned,
   not supported yet" (4.1).
4. Picture-only and blank pages are marked in the map, so playback can skip
   them (4.2).
5. A PDF with only an owner password reads normally.
6. Every broken file and fuzz copy ends in success or a known code, within the
   time limit, with no crash and no `extract.internal` (6).
7. The existing corpus gives no false `empty`, `scanned` or `unreadableText`.
8. The performance budgets still hold, with at most 5% more time.
9. Every chunk passes ST-01 validation; PDF text stays identical between
   Linux and macOS (CI `compare`).

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | A scanned PDF that still has some readable pages (up to 20%): stop, or let the user listen to the readable pages? | **Decided 2026-12-03:** show the message, and offer "Listen to the N pages with text" when there is at least one such page. Nothing is played without the user choosing it. |
| Q2 | How to mark picture-only and blank pages in the map: (a) a new optional field on each page in the ST-01 map (`content`: `text`, `pictureOnly` or `blank`), a small, backward-compatible change to the contract; or (b) no change, and the player works it out from the block roles (but then picture-only and blank pages can't be told apart). | **Decided 2026-12-03: (a), a new optional page field**, with a minor version of the contract. The player and the preview need it, and the story asks for pages to be marked. |
| Q3 | A file whose content doesn't match its name (a PDF named `.docx`): read it as what it really is, or refuse? | **Decided 2026-12-03:** read it as what it really is. The user just wants to listen. An old `.doc` file gets its own message ("save it as .docx"). |
| Q4 | Message language: English only now, or English and Hindi? | **Decided 2026-12-03:** English now, with keys so translation can be added when the app shell (ST-08) sets up languages. |
| Q5 | The 20% "unreadable characters" limit for `unreadableText`: no corpus file comes close (the worst is 319 such characters in a 15-page ACL paper, about 0.5% of its text; 12 of 20 files have none), so the limit is a guess. | **Decided 2026-12-03:** start at 20%, and check it on a generated PDF with a font that has no letter mapping. |
