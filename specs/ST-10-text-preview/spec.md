# ST-10 · Extracted text preview: Spec

| | |
|---|---|
| **Story** | [ST-10](../../docs/story.md#st-10--extracted-text-preview) |
| **PRD** | 8.3 (Processing behaviour), 8.7.1 (page definition, "Start listening from here"), 9.4 (Document preview screen) |
| **Design** | [design/README.md](../../design/README.md): `Preview`, `PreviewDark` (the header line). The text view has no mockup; it uses the app's tokens. |
| **Depends on** | [ST-09](../ST-09-document-import/spec.md) (import, the map and chunks on disk), [ST-01](../ST-01-document-map-contract/spec.md) (map, block roles, position), [ST-08](../ST-08-app-shell/spec.md) (app, tokens, string file) |
| **Used by** | ST-11 (start from section, page or range), ST-13 (speech starts at the chosen point), ST-18 (library) |
| **Status** | Spec approved, 2026-12-04 |
| **Next** | plan.md, after approval |

## 1. Why

After import, the user should see what the app found before listening. Bad
extraction (wrong order, missing text, headers read aloud) is found here, not
ten minutes into listening. The user can also pick the exact paragraph to
start from, which fixes a wrong start point from poor section detection.

## 2. Scope

**In:**
- A preview screen that opens from Ready (ST-09).
- A header: title, page count (marked approximate or virtual where that
  applies), section count, estimated listening time.
- The extracted text, page by page, loaded as the user scrolls.
- Excluded text (headers, footers, page numbers, references) marked, and a
  switch to show or hide it.
- Tap a paragraph → "Start listening from here" → the chosen start is kept.

**Out (later stories):**
- The "Start from" section list, page number and page range (ST-11).
- Speech and the player (ST-13, ST-14). Here the start point is only kept.
- Voice and speed on this screen (ST-12, ST-14).
- Changing what is excluded, or editing the text (Q4).
- Keeping the document after leaving (library, ST-18).

## 3. Terms

- **Map:** `manifest.json` from ST-09: title, pages, sections, totals.
- **Chunk:** `chunks/0001.json` and on: the blocks of 20 pages each.
- **Block:** one paragraph, heading, list item, table row or caption, with a
  page, a section and a **role**.
- **Excluded text:** blocks whose role is not `body` (header, footer, page
  number, reference). ST-01 leaves them out of speech by default.
- **Start point:** an ST-01 position: block, character 0, page, section.

## 4. Requirements

### 4.1 Opening the preview (Q5)

- When reading ends with Ready (ST-09), the preview opens.
- The skipped-pages note from ST-09 ("Pages 4 and 9 have no text to read...")
  is shown at the top of the preview.
- Back from the preview drops the import, as Done did in ST-09 (until the
  library, ST-18).

### 4.2 The header

As in the Preview mockup:
- the **title** (from the map; long titles wrap to two lines, then end with "…");
- one line: **pages · sections · listening time**, for example
  "120 pages · 5 sections · approx. 3 h 10 min".
- Pages are labelled by kind (PRD 8.7.1):
  - PDF: "120 pages";
  - DOCX: "about 34 pages" (approximate);
  - TXT and pasted text: "12 virtual pages".
- No sections: "No sections" is left out; the line shows pages and time only.
- **Listening time** = words of spoken text (body blocks) ÷ 150 words a
  minute (Q2), rounded: under 1 hour to the minute ("approx. 25 min"), from
  1 hour to 5 minutes ("approx. 3 h 10 min"); under 1 minute "less than 1 min".

### 4.3 The text

- Shown in reading order, one page after another, with a small page label at
  each page start: "Page 12" (PDF with a printed number: "Page 12 (printed
  4)"; DOCX "Page 12 (approx.)"; TXT "Virtual page 12").
- Headings look like headings (bigger, bold); list items keep a bullet; table
  rows are shown as plain lines; captions are smaller.
- Pages with no text say so in one muted line: "No text on this page".
- Only what is on screen and close to it is built. Chunks are read from disk
  as needed, not all at once.
- Scrolling stays smooth on the Nord for the largest corpus document (6).
- A scroll bar can be dragged, to move quickly through long documents.

### 4.4 Excluded text (Q3)

- Excluded blocks are shown muted, with a small label for their role:
  "Header", "Footer", "Page number", "Reference".
- A switch **"Show skipped text"** at the top of the text. Default: on (Q3).
- Turning it off hides those blocks. The reading place stays on the same
  paragraph.
- The choice is kept for the session; it does not change what is spoken.

### 4.5 Start listening from here

- Tapping a body paragraph (or heading, list item, table row) opens a small
  sheet with **"Start listening from here"** and **Cancel**. The sheet shows
  the start of that paragraph and its page.
- Excluded blocks can't be chosen; tapping one does nothing.
- Choosing it keeps the start point (ST-01 position) with the import, and the
  paragraph gets a "Starts here" marker. A second choice replaces the first.
- Until the player exists (ST-13), a line under the header says
  "Starts at page 42" (or "Starts at the beginning"), and a note says
  listening comes in a later version (Q1).
- The screen reader reads each paragraph as one item, with "Double-tap to
  choose where listening starts".

## 5. Edge cases

- **Very long documents** (2,000 pages): opening shows the header and the
  first page within 1 second; later pages load while scrolling.
- **Huge paragraphs** (a TXT file with no breaks): a block is shown in full,
  but split into parts of about 2,000 characters for drawing, so scrolling
  stays smooth.
- **Scanned with some text pages** (ST-09 "Listen to the N pages with
  text"): the preview shows only the pages with text; the others say "No text
  on this page".
- **A chunk file is missing or broken** (should not happen): the pages it
  holds say "This part couldn't be shown", and the rest still works.
- **Right-to-left or mixed text:** shown as the phone draws it; no extra
  work in this story.
- **Title missing in the map:** the file name is used (as ST-02 to ST-04 do).

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Header values for PDF, DOCX, TXT and pasted maps | As in 4.2, unit tests |
| Listening time rounding | As in 4.2, unit tests |
| First page shown after Ready, largest corpus PDF, Nord | < 1 s |
| Scrolling the largest corpus document on the Nord (profile build) | No dropped frames on most frames: 95% of frames under 16 ms |
| Memory while scrolling the largest corpus document | Stays under 150 MB more than at start |
| Show skipped text off and on | Same paragraph stays at the top |
| Start point saved | Matches the tapped block (position test against the ST-01 schema) |
| Accessibility (ST-08 set), both themes, 200% text | Pass on the preview and the sheet |
| ST-08 and ST-09 tests and goldens | Still pass (Ready now opens the preview) |

## 7. Errors

No new error messages beyond 5 ("This part couldn't be shown"). Problems
found while reading are ST-09's.

## 8. Acceptance criteria

1. The preview shows the title, the page count (labelled approximate or
   virtual where that applies), the section count and the estimated
   listening time (4.2).
2. The text scrolls smoothly for long documents and is built lazily (4.3, 6).
3. Excluded text (headers, footers, page numbers, references) is visibly
   marked and can be shown or hidden (4.4).
4. The user can tap a paragraph and choose "Start listening from here"; the
   start point is kept (4.5).
5. The checks in section 6 pass on Android, and the iOS build compiles (with
   the ST-08 iOS check, after 2027-01-01).

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | There is no player until ST-13/14. What should "Start listening from here" do now? | **Decided 2026-12-04:** keep the start point (an ST-01 position) with the import and mark the paragraph "Starts here"; show "Starts at page 42" under the header, with a short note that listening comes later. ST-11 and ST-13 then use the saved point. The other choice, hiding the action until ST-13, leaves criterion 4 untested. |
| Q2 | Which speaking rate for the listening time? | **Decided 2026-12-04:** 150 words a minute at normal speed (a common rate for phone voices). One constant; ST-14 divides by the chosen speed. |
| Q3 | Excluded text: shown (muted, labelled) by default, or hidden? | **Decided 2026-12-04:** shown by default, so the user sees what will be skipped; the switch hides it. The story says "visibly marked", which is only true when shown. |
| Q4 | Can the user change what is excluded here (for example, include references)? | **Decided 2026-12-04:** not in ST-10: view only. Choosing what to include belongs with the scope choices in ST-11, or a later story. |
| Q5 | After reading ends, open the preview straight away, or show Ready with an "Open preview" button? | **Decided 2026-12-04:** open it straight away: Ready is a step with nothing to do. The Ready line's facts (pages, sections) are in the preview header. |
