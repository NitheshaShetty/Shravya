# ST-06 · Text cleanup: Spec

| | |
|---|---|
| **Story** | [ST-06](../../docs/story.md#st-06--text-cleanup) |
| **PRD** | 8.3 ("Remove unnecessary repeated headers and footers", "Skip page numbers, headers, footers, or references where practical") |
| **Depends on** | [ST-01](../ST-01-document-map-contract/spec.md): block roles. [ST-02](../ST-02-pdf-extraction/spec.md), [ST-03](../ST-03-docx-extraction/spec.md), [ST-04](../ST-04-txt-extraction/spec.md), [ST-05](../ST-05-section-detection/spec.md), all Done. |
| **Status** | Done, 2026-12-03. See [verification](verification.md) |
| **Next** | [plan.md](plan.md) |

## 1. Why

A listener should not hear "Annual Report 2024 … page 37" at the top of every page, or "docu… ment" where a word was split at a line end. Today every block has `role: body`, so all of it would be read aloud.

ST-01 already has the roles: `header`, `footer`, `pageNumber` and `reference`. Every role except `body` is **left out of speech by default but kept in the map**, so the user can turn the exclusion off (ST-01 4.3). So the extractors only need to **set the right role**; the player (ST-13) does the skipping. Nothing is deleted.

Earlier stories left these to ST-06:
- ST-02: header, footer and page-number roles, and joining hyphenated line breaks.
- ST-03: footnotes ("decide alongside the reference role") and contents pages.
- ST-04: repeated lines in text exported from PDFs.
- ST-05: running headers are skipped as headings, but not yet marked.

## 2. Scope

**In scope**
1. **PDF:** running headers and footers (text repeated at the top or bottom of pages) get `role: header` or `footer`.
2. **PDF:** standalone page numbers ("12", "Page 12", "- 12 -", "12 of 120", "xii") at the top or bottom of a page get `role: pageNumber`.
3. **PDF:** words split by a hyphen at a line end are joined ("docu-" + "ment" becomes "document"), also across a page break (Q2).
4. **TXT:** standalone page-number lines in text exported from a PDF get `role: pageNumber` (Q4).
5. **References (Q3):** blocks of a section titled "References", "Bibliography" or "Works Cited" get `role: reference`.
6. A **cleanup corpus** with ground truth, and measured results.

**Out of scope**

| Not here | Where | What ST-06 does instead |
|---|---|---|
| Skipping the flagged text when speaking, and the setting to turn that off | ST-13 (speech), ST-14 (player) | Sets the role; the map keeps every block. |
| DOCX headers and footers | Not needed | Word keeps them in separate parts, which are never extracted (ST-03). |
| Footnotes and endnotes (Q5) | Later | DOCX footnotes stay unread (ST-03); PDF footnote text stays `body`. |
| Marking a printed table of contents | Later | Contents lines stay `body` (they are already never sections, ST-05). |
| Skipping tables | A later setting | Tables stay `body`. |
| Repeated lines in TXT other than page numbers | Later | Kept as `body`: without page positions, a repeated line could be a refrain or a list item. |

## 3. Terms

| Term | Meaning |
|---|---|
| **Running header / footer** | Text a document repeats at the top / bottom of its pages: a title, a chapter name, a date, a URL, a confidentiality line. It may change with the chapter, and alternate between left and right pages. |
| **Margin** | The top or bottom 8% of the page (the same band ST-05 uses). |
| **Standalone page number** | A block that is only a page number, in any common form, with nothing else in it. |
| **Line-end hyphen** | A hyphen at the very end of a line, splitting a word over two lines. |

## 4. Requirements

### 4.1 General

- Roles are set **before a block's chunk is sent**, like ST-05's sections: nothing already sent ever changes. For PDF, the first chunk's pages (up to 20) are judged together; later pages as they come.
- A block with a role other than `body` never starts a section. A running header that repeats a chapter title stays a header, and the chapter starts at its real heading (ST-05 already skips it as a heading).
- The block's **text is never changed** for roles: flagged blocks keep their text, so turning exclusion off reads them as they were.
- Extractor versions are bumped (PDF, TXT), because the output changes.

### 4.2 Headers and footers (PDF)

A block is a **header** (top margin) or **footer** (bottom margin) when:
- it is in the margin, and
- the same text, with digits ignored ("Page 3" and "Page 4" count as the same), is in the same margin on **at least 3 pages, and on at least half of the pages of its stretch** (Q1).

Also:
- Left and right pages are counted separately when a document alternates (a book title on left pages, a chapter title on right pages).
- A header that changes with each chapter counts: each version is judged on its own pages.
- A margin block that is a section heading found by ST-05 is never a header.
- Text in the margin that is **not** repeated (a one-off note at the bottom of a page) stays `body`.

### 4.3 Page numbers (PDF and TXT)

- **PDF:** a block in the margin that is only a page number gets `role: pageNumber`, whether or not it repeats. Forms: `12`, `Page 12`, `page 12 of 120`, `12 / 120`, `- 12 -`, `[12]`, roman `xii`, and the Devanagari digits `१२`.
- A page number that is part of a header line ("Annual Report 2024 · 37") makes the whole block a header, not a page number.
- **TXT (Q4):** a line that is only a page number in one of those forms, standing on its own between blank lines or form feeds, gets `role: pageNumber`.

### 4.4 Line-end hyphens (PDF, Q2)

- Inside a block, a line that ends with a letter followed by `-`, where the next line starts with a lower-case letter, is joined **without the hyphen**: "docu-" + "ment" gives "document".
- The hyphen is **kept** (lines joined with no space) when the next line starts with a capital or a digit ("non-" + "English", "COVID-" + "19"), or when the part before the hyphen is a single letter ("e-" + "mail").
- A soft hyphen (U+00AD) at a line end is always removed.
- **Across a page break:** when the last block of a page ends with a line-end hyphen and the next page's first body block starts with a lower-case letter, the rest of the word moves back to the first page ("docu-ment" on page 5), and the first block of page 6 starts after it. Both still follow ST-01's `continues` rule.
- The joined text is what is spoken and what search sees.

### 4.5 References (Q3)

- The blocks of a section titled "References", "Bibliography", "Works Cited" or "Literature Cited" (any case, with or without numbering), up to the next section at the same or a higher level, get `role: reference`. The heading itself stays `heading` with role `body`, so the user hears that the references start.
- In a PDF or DOCX without sections, nothing is marked as reference.

## 5. Edge cases

| Case | Expected |
|---|---|
| A title page with the document title in big letters at the top | Not a header (it is on 1 page). |
| A header on every page but the first | Header from page 2 on. |
| Chapter name as the running header, changing every chapter | Each chapter's version is a header on its own pages. |
| A footer with a date and a page number ("March 2024 · Page 7") | Footer. |
| A two-line footer (confidentiality line, then a URL) | Both lines footers. |
| Slides with the same logo text or deck title on every slide | Header or footer. |
| A short document (2 to 3 pages) | Headers need 3 pages; a 2-page document gets page numbers only. |
| "well-" + "known" at a line end | "wellknown" (the rule cannot tell a compound from a split word without a dictionary; Q2). |
| A hyphen at the end of the last line of a page, the next page starting with a heading | Not joined (a heading is not lower case). |
| Text exported from a PDF as TXT, with "Page 12" lines | Those lines become `pageNumber` (Q4). |
| A page number in the middle of a page (a figure label "3") | Stays `body` (not in the margin). |
| Hindi PDF with Devanagari page numbers | Page numbers flagged the same way. |

## 6. Quality corpus and acceptance thresholds

**Corpus:** the existing PDF corpus (20 files; 32 hand-checked pages), plus generated test files for the edge cases. For each checked page, the expected role of each margin block is written by hand from the page (CI renders the page as an image for checking), and every line-end hyphen on the page is listed with its expected result.

**Thresholds** (on the checked pages):

| Measure | Threshold |
|---|---|
| Headers, footers and page numbers found (recall) | ≥ 90% |
| Flagged blocks that really are headers, footers or page numbers (precision) | ≥ 98% (flagging body text loses words from speech) |
| Body text wrongly flagged, as a share of body words | ≤ 0.2% |
| Line-end hyphens joined as expected | ≥ 95% |
| Text completeness against ground truth, with flagged blocks included | Unchanged from ST-02 (≥ 98%) |
| Every chunk passes ST-01 validation | 100% |
| Performance (ST-02 to ST-05 budgets) | Still met; whole-document time up by at most 5% |

## 7. Errors

No new error codes. Cleanup never fails an extraction: if it goes wrong, blocks stay `body` and the problem is reported.

## 8. Acceptance criteria

1. Running headers and footers in PDFs get `role: header` / `footer` (4.2); one-off margin text stays `body`.
2. Standalone page numbers get `role: pageNumber` in PDF, and in TXT (Q4).
3. Flagged blocks keep their text and stay in the map; nothing is deleted.
4. Line-end hyphens are joined as in 4.4, also across a page break.
5. References sections get `role: reference` (Q3).
6. Roles are decided before a block's chunk is sent; a flagged block never starts a section.
7. The corpus thresholds in section 6 are met, or the misses are recorded and a decision is taken.
8. The performance budgets still hold on the Nord, with at most 5% more time.
9. Every chunk passes ST-01 validation; PDF text stays identical between Linux and macOS (CI `compare`).

## 9. Open questions

| # | Question | Answer |
|---|---|---|
| Q1 | How often must text repeat to be a header or footer? The story says "most pages". | **Decided 2026-12-03:** **On at least 3 pages, and at least half the pages of its stretch.** "Most pages" of the whole document would miss chapter titles used as running headers, which change every few pages. |
| Q2 | Line-end hyphens: join "docu-ment" to "document"? Without a dictionary, "well-known" split at a line end becomes "wellknown". | **Decided 2026-12-03:** **Yes, join, with the exceptions in 4.4** (capital or digit after, single letter before). Splits like "docu-ment" are far more common in justified text than compounds broken exactly at their hyphen, and "docu ment" is worse to hear than "wellknown". |
| Q3 | Mark references sections as `reference` (left out of speech by default)? The story does not ask, but the PRD does ("skip references where practical"), and ST-05 now finds those sections. | **Decided 2026-12-03:** **Yes, for sections titled References, Bibliography, Works Cited or Literature Cited.** A paper's reference list is long and rarely worth hearing; the user can turn it back on. |
| Q4 | TXT: flag anything? | **Decided 2026-12-03:** **Only standalone page-number lines.** Repeated lines in plain text can be refrains or list items, and TXT has no page positions to tell. |
| Q5 | Footnotes: read them (ST-03 Q2 left this to ST-06)? | **Decided 2026-12-03:** **Not in ST-06.** PDF footnote text stays `body` where it is; DOCX footnotes stay unread. Marking PDF footnotes reliably (small text above the footer, with a number) is its own piece of work, best done with a user setting in a later story. |
