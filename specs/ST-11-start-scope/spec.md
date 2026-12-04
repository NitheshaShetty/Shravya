# ST-11 · Start from section, page or range: Spec

| | |
|---|---|
| **Story** | [ST-11](../../docs/story.md#st-11--start-from-section-page-or-range) |
| **PRD** | 8.7.1 (all), 9.4 (Document preview screen) |
| **Design** | [design/README.md](../../design/README.md): `Preview`, `PreviewDark` (the "Start from" card with Section and Page tabs, the stop option and the button) |
| **Depends on** | [ST-10](../ST-10-text-preview/spec.md) (preview screen, start point), [ST-05](../ST-05-section-detection/spec.md) (sections), [ST-01](../ST-01-document-map-contract/spec.md) (scope kinds, resolving a scope, errors) |
| **Used by** | ST-13 (speech plays the chosen scope), ST-14 (player "Go to"), ST-18 (library keeps the scope) |
| **Status** | Spec approved, 2026-12-04 |
| **Next** | plan.md, after approval |

## 1. Why

People often want only part of a document: one chapter, everything from
page 42, or pages 10 to 25. They should not have to listen from the start or
hunt with a seek bar. ST-10 lets them tap a paragraph; ST-11 adds the quick
ways: pick a section from a list, or type a page number, and choose whether
to stop at the end.

## 2. Scope

**In:**
- A **"Start from"** card on the preview screen with two tabs: **Section**
  (a list with page numbers) and **Page** (a number field).
- A **stop option**: play one section only, or a page range, then stop.
- Checking page input against the page count, with a clear message.
- Keeping the chosen scope with the import (the library item comes in
  ST-18), and showing it in the preview.
- Hiding the Section tab when the document has no sections.

**Out (later stories):**
- Playing anything (ST-13, ST-14). Here the scope is only kept, as in ST-10.
- "Go to" in the player, Previous and Next section, "Return to where you
  were" (ST-14).
- "Resume from..." on a library item (ST-18).
- Counting usage only for the chosen part (ST-19, PRD Open Question 5).
- Typing printed page numbers (for example "iv" or "4" for a PDF whose
  page 4 is the 12th page). Page input is the page index; the printed number
  is shown as a hint.

## 3. Terms

- **Scope:** what to play, as ST-01 defines it: `whole`, `startFrom` (a
  section, a page or a block), `sectionOnly`, `pageRange`.
- **Page:** the page index the preview shows: PDF page, DOCX approximate
  page, TXT virtual page. Valid pages are 1 to N, the page count.
- **Start point:** where the scope starts (ST-01 resolves it to a spoken
  block).

## 4. Requirements

### 4.1 Where the control is

- The **"Start from"** card sits in the preview, under the header and above
  the "Show skipped text" switch, and scrolls away with the header (ST-10).
- It has two tabs, **Section** and **Page**. The Section tab is selected
  first when the document has sections.

### 4.2 Section tab

- Shows the sections from the map, in reading order, each with its page:
  "3. Pricing   p. 42". Sub-sections (levels 2 and 3) are indented.
- Long lists (hundreds of sections) stay quick: the card shows the first
  few, and "All sections (N)" opens the full list (Q2).
- Tapping a section selects it. The stop option (4.4) reads **"Play only
  this section, then stop"**.
- The button reads **"Start from Pricing"**, or **"Play Pricing only"**
  when the stop option is on.

### 4.3 Page tab

- A number field **"Start at page"**, with the valid range under it:
  "Page 1 to 120" (DOCX "Page 1 to 34 (approx.)", TXT "Virtual page 1 to
  12").
- When the page is valid, a hint shows where it is: "In 3. Pricing · PDF
  page 42 (printed 30)" (the section, and the printed number when the PDF
  has one and it differs).
- Not a whole number, below 1 or above N: the field is marked, the message
  **"Enter a page from 1 to N"** is shown, and the button is disabled
  ("Enter a valid page").
- The stop option reads **"Stop at page"** with a second number field, the
  end page (Q1). It starts at the last page of the start page's section (the
  last page of the document when there are no sections).
- An end page before the start page, or above N: **"Enter an end page from
  S to N"**, and the button is disabled.
- The button reads **"Start from page 42"**, or **"Play pages 42 to 70"**
  when the stop option is on.

### 4.4 Choosing

- Pressing the button keeps the scope with the import (Q3): it replaces any
  earlier choice, including a paragraph picked with "Start listening from
  here" (ST-10). Tapping a paragraph later replaces this scope in turn.
- The text jumps to the start point, which gets the "Starts here" marker
  (ST-10). With a stop, the last block gets an **"Ends here"** marker.
- The line under the header shows the scope:
  - "Starts at page 42" (start from a page or a paragraph);
  - "Starts at 3. Pricing (page 42)";
  - "Plays 3. Pricing only (pages 42 to 70)";
  - "Plays pages 10 to 25";
  - "Starts at the beginning" (whole document).
- **"Start from the beginning"** (a text button next to that line, shown
  when a scope is set) goes back to the whole document.
- Until the player exists, the ST-10 note stays: listening comes in a later
  version, and the choice is kept.

### 4.5 No sections

- When the map has no sections, the Section tab is hidden. The card shows
  the Page tab only, with one line: **"No sections were found in this
  document. Choose a page instead."**

## 5. Edge cases

- **Start page has no text** (image-only, or only excluded text): the start
  moves to the next page with spoken text, and the hint says so: "Page 5 has
  no text to read. Starts at page 6." (ST-01 6.2). If no later page has
  text, the button is disabled with "No text to read from page 5 on."
- **A section or range with no spoken text** (for example only references):
  the button is disabled with "Nothing to read in this part."
- **Start page in the middle of a section:** start at the page, and the hint
  names the section (4.3).
- **Excluded text inside a range:** still skipped; the range does not change.
- **Very long section lists** (the LibreOffice guide has 899): the full list
  scrolls smoothly and opens in under 1 second on the Nord.
- **Pasted text and TXT:** virtual pages, as in ST-10; sections only where
  ST-05 found them.
- **Leaving the field empty:** the button is disabled ("Enter a valid
  page"), with no error message until the user has typed something.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Each scope kind, built from the card | Matches ST-01 and resolves (unit and widget tests) |
| Page validation | Below 1, above N, 0, empty, letters, decimals, start after end: right message, button disabled |
| Labels by page kind | PDF, DOCX (approx.), TXT and pasted (virtual), PDF with printed labels |
| No sections | Section tab hidden, the note shown |
| Saved scope | Written with the import, read back the same (ST-01 scope schema) |
| Jump to the start point | The start block is on screen with its marker |
| Full section list, 899 sections, Nord | Opens in < 1 s, scrolls smoothly |
| Accessibility (ST-08 set), both themes, 200% text | Pass on the card, the full list and the messages |
| ST-08 to ST-10 tests and goldens | Still pass (preview golden updated for the card) |

## 7. Errors

The page messages in 4.3 and the edge-case lines in 5. They use the
valid range, as ST-01 asks ("never clamp silently").

## 8. Acceptance criteria

1. A "Start from" control offers Section (a list with page numbers) and
   Page number (4.1 to 4.3).
2. Page input is checked against the page count. Out-of-range input shows
   "Enter a page from 1 to N" and blocks the choice (4.3).
3. The user can choose a single section only, or a page range that stops at
   its end (4.2 to 4.4).
4. The chosen scope is kept with the import and shown in the preview; the
   library keeps it from ST-18 on (4.4, Q3).
5. The Section option is hidden when no sections exist (4.5).
6. The checks in section 6 pass on Android and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | The mockup's stop option on the Page tab stops at the end of the page's section. The story asks for a page range (for example 10 to 25). Which? | **Decided 2026-12-04:** an end-page field ("Stop at page"), filled in with the end of the page's section. It covers both: the mockup's default, and any range. |
| Q2 | Section list: all sections in the card, or a short list plus a full list? | **Decided 2026-12-04:** a short list plus "All sections (N)". The card shows up to 5 (the current one and the next ones); the full list opens as its own screen. 899 sections can't sit in a card. No search in ST-11. |
| Q3 | "Saved with the library item": the library comes in ST-18. | **Decided 2026-12-04:** keep the scope in the import folder (a scope file next to ST-10's start point, which it replaces). ST-18 keeps the folder, so the scope comes along. |
| Q4 | There is no player yet. What does the button do? | **Decided 2026-12-04:** keep the scope and show it, as ST-10 did with "Start listening from here" (ST-10 Q1). The note "Listening comes in a later version" stays. |
| Q5 | Should the Section and Page choice also offer "Whole document" as a third tab? | **Decided 2026-12-04:** no. The mockup has two tabs. "Start from the beginning" next to the scope line (4.4) does the same with less on screen. |
