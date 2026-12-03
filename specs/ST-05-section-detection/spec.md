# ST-05 · Section detection and fallback: Spec

| | |
|---|---|
| **Story** | [ST-05](../../docs/story.md#st-05--section-detection-and-fallback) |
| **PRD** | 8.3, 8.7.1 (Section detection and fallback) |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md): the section shape. [ST-02](../ST-02-pdf-extraction/spec.md), [ST-03](../ST-03-docx-extraction/spec.md), [ST-04](../ST-04-txt-extraction/spec.md), all Done: the three extractors this story adds sections to. |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | [plan.md](plan.md) |

## 1. Why

Users pick "Chapter 3" far more easily than "page 57". The PRD wants a section list wherever one can be found, and an honest "no sections found" otherwise, so the UI can hide the picker and offer page entry instead (PRD 8.7.1).

Today every map says `hasSections: false`. The extractors already keep what this story needs:
- **DOCX** marks heading blocks and keeps their level (ST-03).
- **PDF** keeps each block's font size and weight, and a "heading-like" flag (ST-02).
- **PDF outlines** (bookmarks) are in the file, and PDFium can read them.

## 2. Scope

**In scope**
1. **Sections in the map** for PDF and DOCX (and TXT, see Q4): the section list in the manifest, `hasSections`, the section count, and each block's `section`, as ST-01 4.4 defines.
2. **PDF:** use the outline when the file has a usable one. Otherwise detect heading-like lines from font size, weight and numbering.
3. **DOCX:** Heading 1 to 3 become sections.
4. **The fallback:** when nothing is found, the map says so (`hasSections: false`, an empty list). This is already the ST-01 rule; this story makes sure it is only used when there really are no sections.
5. **Heading blocks for PDF:** a block that starts a section gets `kind: heading`, as DOCX headings already do.
6. A **section corpus** with ground truth, and measured results.

**Out of scope**

| Not here | Where | What ST-05 produces instead |
|---|---|---|
| The section picker, "no sections found" message and page entry in the UI | ST-11 | The map's `sections` and `hasSections`. |
| Navigating between sections during playback | ST-16 | The map's sections. |
| Removing running headers and footers that look like headings | ST-06 | Heading detection skips text repeated at the top or bottom of many pages (4.3), but does not remove it. |
| A table of contents as a section | ST-06 | A printed contents page is not a source of sections, and its lines never become sections (4.3). |
| Sections deeper than 3 levels | Never (ST-01 4.4) | Deeper headings stay inside their level-3 parent. |

## 3. Terms

| Term | Meaning |
|---|---|
| **Section** | A heading-led part of the document, at level 1, 2 or 3 (ST-01 4.4). |
| **Outline** | The PDF's own bookmark tree, shown in a viewer's side panel. Each entry has a title and a target page. |
| **Heading-like line** | A short line in a PDF that looks like a heading: larger or bolder than the body text, or numbered like "2.1 Methods". |
| **Body text size** | The font size most of the document's text uses. |

## 4. Requirements

### 4.1 General

- Sections follow ST-01 4.4 exactly: ID, title, level 1 to 3, parent, start block, start page, in document order. End points are derived, never stored.
- **Every block's `section`** is the deepest section that contains it. Blocks before the first section have `section: null`.
- **Sections are known as the chunks are sent** (Q1). A chunk is never sent with a section that changes later, so "Start from Chapter 3" works as soon as Chapter 3's pages are ready, and the first chunk is not delayed past its budget.
- Section titles are the heading's text, normalised (as block text), without numbering stripped: "2.1 Methods" stays "2.1 Methods".
- A section title longer than 120 characters is cut at a word boundary and ends with "…".
- The extractor versions are bumped, because the output changes.

### 4.2 PDF with an outline

- An outline is **usable** when it has at least 2 entries that point to pages in the document (Q5).
- Each outline entry at depth 1 to 3 becomes a section at that level. Deeper entries are ignored; their text stays in their parent's section.
- **Start page** is the entry's target page. **Start block** is the block on that page whose text best matches the entry's title; that block becomes `kind: heading`. If no block matches well, the start block is the first block on that page with text, and its kind is left as it is.
- Entries that point outside the document, or to a page before the previous entry at the same level (out of order), are dropped.
- Entries with the same target page and title as an earlier entry are dropped (duplicates).

### 4.3 PDF without a usable outline: heading detection

A block is a heading when **all** of these hold:
- It is short: at most 15 words, on 1 or 2 lines.
- It does not end with a full stop, comma, colon or semicolon (a numbered heading's own dot, as in "2.", is allowed).
- **And** at least one of:
  - its font is at least 1.15 times the body text size;
  - it is bold, while body text is not, and it stands as its own block;
  - it starts with section numbering ("1", "2.1", "3.4.2", "Chapter 4", "Part II", "Appendix A") and is at least as large as body text and bold or larger.

It is **not** a heading when:
- it is text repeated at the top or bottom of 3 or more pages (a running header or footer);
- it is a line of a table of contents (ends with a page number, often after dot leaders);
- it is a figure or table caption ("Figure 3:", "Table 2.");
- it is only a number (a page number).

**Levels:**
- By numbering depth when present: "2" or "Chapter 2" is level 1, "2.1" level 2, "2.1.3" level 3.
- Otherwise by font size: among the heading sizes on the pages read before the first chunk (Q1), the largest is level 1, the next level 2, the next level 3. A later heading larger than all of them is level 1; one smaller than all of them is level 3.
- A heading never sits more than one level below its parent; a jump (level 1 straight to 3) is raised to 2.

**Body text size** is the size of most of the characters on the pages read before the first chunk is sent (Q1).

### 4.4 DOCX

- Paragraphs styled **Heading 1, 2 and 3** (or with outline levels 0 to 2) become sections at levels 1, 2 and 3. Their blocks are already `heading` blocks.
- **Title** (level 0) is not a section. It stays a `heading` block before the first section.
- Heading 4 to 9 stay `heading` blocks inside their level-3 parent.
- An empty heading (no text) is not a section.

### 4.5 TXT (Q4)

- Lines that are chapter headings by a narrow rule become level-1 sections: a paragraph of at most 20 words (8 until the G2 decision of 2026-12-03; long titles wrapped over two lines are one paragraph in blank-line mode) that starts with "Chapter", "CHAPTER", "Part", "PART", "Book", "BOOK" or "अध्याय", followed by a number or a Roman numeral, optionally followed by a title.
- Those paragraphs become `kind: heading`.
- Nothing else in TXT is a section. A TXT file without such lines keeps `hasSections: false`.

### 4.6 Fallback

- No usable outline and no detected heading (PDF), no Heading 1 to 3 (DOCX), no chapter lines (TXT): `hasSections: false`, `sections: []`, `totals.sections: 0`, and every block has `section: null`.
- **A single section is still a section list.** One heading gives `hasSections: true` with one section.

### 4.7 Performance

- The budgets of ST-02, ST-03 and ST-04 still hold on the Nord: first chunk and whole document, and memory.
- Section detection adds at most 10% to the whole-document time.

## 5. Edge cases

| Case | Expected |
|---|---|
| PDF outline with a single entry ("Cover") | Not usable: headings are detected instead. |
| PDF outline entry pointing to a page with no text (an image page) | Start page is that page; start block is the next block with text, on a later page if needed, and start page moves with it. |
| PDF outline deeper than 3 levels | Levels 4 and deeper are ignored. |
| Academic paper: "Abstract", "1 Introduction", "2 Related Work", "2.1 …" | Detected: level 1 for "1 …", level 2 for "2.1 …". "Abstract" and "References" are level 1. |
| A bold first sentence of a paragraph ("Note. The …") | Not a heading: it is part of a longer block, or ends with a full stop. |
| Running header repeating the chapter title on every page | Not a heading (repeated on 3 or more pages). |
| Printed table of contents | No section from its lines. |
| Slides (every page title large) | Each slide title becomes a level-1 section. |
| DOCX using only "Title" and normal text | `hasSections: false`. |
| DOCX headings that skip a level (Heading 1 then Heading 3) | The Heading 3 becomes level 2 under the Heading 1. |
| Gutenberg book with "CHAPTER I." lines | One level-1 section per chapter. |
| Hindi PDF or DOCX | The same rules; numbering also in Devanagari digits (१, २.१). |
| Scanned PDF (no text) | `hasSections: false`, as today. |

## 6. Quality corpus and acceptance thresholds

**Corpus:** the existing PDF, DOCX and TXT corpora. For each file, the **expected section list** (title, level, start page) is written by hand from the file itself: from the outline where there is one, else from reading the document.

| Kind | At least |
|---|---|
| PDF with a usable outline | 6 |
| PDF without one, with real headings (papers, slides) | 5 |
| PDF with no sections at all | 1 |
| DOCX with Heading 1 to 3 | 4 |
| DOCX without heading styles | 1 |
| TXT with chapter lines | 2 |
| TXT without | 1 |
| Hindi | 1 (reported only) |

**Thresholds:**

| Measure | Threshold |
|---|---|
| PDF with an outline: outline entries at levels 1 to 3 found as sections, with the right level and start page | 100% |
| DOCX: Heading 1 to 3 paragraphs found as sections, with the right level | 100% |
| TXT: chapter lines found as sections | 100% |
| PDF without an outline: expected level-1 sections found (recall) | ≥ 90% |
| PDF without an outline: detected sections that are real headings (precision) | ≥ 90% |
| Detected sections with the right start page | 100% |
| Files with no sections reported as `hasSections: false` | 100% |
| Output passes ST-01 validation | 100% of files |
| Performance (4.7) | Met on the reference phone |

## 7. Errors

No new error codes. Section detection never fails an extraction: if anything goes wrong while building sections, the map falls back to no sections (4.6), and the problem is reported in the extraction report.

## 8. Acceptance criteria

1. PDF, DOCX and TXT maps carry sections as ST-01 4.4 defines, and pass ST-01 validation, including each block's `section`.
2. A PDF with a usable outline gets one section per outline entry at levels 1 to 3, with the right start page.
3. A PDF without one gets sections from heading-like lines (4.3), and running headers, contents lines, captions and page numbers are never sections.
4. DOCX Heading 1 to 3 become sections at levels 1 to 3; Title and Heading 4 to 9 do not.
5. TXT chapter lines become level-1 sections (Q4).
6. Each section's start block is on its start page, and is a `heading` block where one matches.
7. A document with no sections says so: `hasSections: false` and an empty list.
8. Sections are decided as chunks are sent: no block's section changes after its chunk has gone (Q1).
9. The corpus exists with expected section lists, and the thresholds in section 6 are met, or the misses are recorded and a decision is taken.
10. The performance budgets of ST-02 to ST-04 still hold on the Nord, and detection adds at most 10% to whole-document time.

## 9. Open questions

| # | Question | Answer |
|---|---|---|
| Q1 | Chunks are sent while the file is still being read, but blocks carry their section. When are sections decided? | **Decided 2026-12-02:** **As the chunks go.** DOCX headings and the PDF outline are known in time. For PDF heading detection, the body text size is taken from the pages read before the first chunk (20 pages, or the whole document if shorter), then fixed. Nothing already sent ever changes. The alternative, deciding at the end and re-sending every chunk, would delay "start from a section" until the whole file is read. |
| Q2 | How deep? | **Decided 2026-12-02:** **Levels 1 to 3** (ST-01 4.4). Deeper headings stay inside their level-3 parent. |
| Q3 | Should a section's title keep its numbering ("2.1 Methods")? | **Decided 2026-12-02:** **Yes, as written.** It matches what the user sees in the document, and helps tell sections apart. |
| Q4 | Should TXT get sections? The story lists PDF and DOCX only, but long text files (books) have chapters. | **Decided 2026-12-02:** **Yes, with the narrow chapter-line rule in 4.5.** Books are the main long TXT use. Nothing else in a text file is reliable enough. |
| Q5 | When is a PDF outline worth using instead of detection? | **Decided 2026-12-02:** **When it has 2 or more entries pointing into the document.** A one-entry outline ("Cover") is usually generated by the writing software, not the author. |
| Q6 | If a PDF has both a usable outline and clear headings, which wins? | **Decided 2026-12-02:** **The outline**, the author's own list. Detection is used only without one. |
