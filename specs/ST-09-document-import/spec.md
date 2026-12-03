# ST-09 · Document import and validation: Spec

| | |
|---|---|
| **Story** | [ST-09](../../docs/story.md#st-09--document-import-and-validation) |
| **PRD** | 8.2 (Document upload), 9.2 (Home, primary action), 9.3 (Document import screen) |
| **Design** | [design/README.md](../../design/README.md): Home (`Main`, `HomeDark`), "Turn a document into audio" card |
| **Depends on** | [ST-07](../ST-07-file-detection/spec.md) (file type from content, messages), [ST-08](../ST-08-app-shell/spec.md) (app, Home tab, tokens, string file). ST-02 to ST-04 (extractors). |
| **Used by** | ST-10 (preview of the extracted text), ST-18 (library), ST-20 (processing statuses) |
| **Status** | Spec and plan approved, 2026-12-03 |
| **Next** | plan.md, after approval |

## 1. Why

Today the Home card says "Coming soon". The user can't bring a document into
the app. This story opens the door: the user picks a PDF, Word or text file
(or pastes text), sees what they picked, and learns at once whether the app
can use it.

Much of the checking already exists. ST-07 can tell what a file really is
from its first bytes, and has a plain message for every problem (damaged,
locked, scanned, empty, too large). This story is where those messages first
reach the screen.

## 2. Scope

**In scope**
1. **The Home card works** (4.1): "Choose a file" and "Paste text", as in the
   mockup, with the type chips and "up to 50 MB".
2. **Choosing a file** with the phone's own picker, PDF, DOCX and TXT only
   (4.2).
3. **The import screen** (4.3): name, size and type, the checks, Remove and
   Continue.
4. **Quick checks** the moment a file is picked (4.4): size, and what the file
   really is.
5. **Reading the document** after Continue, with the ST-07 result (Q1, 4.5).
6. **Paste text** (4.6).
7. **The file kept safely** while it is in use (Q2, 4.7).

**Out of scope**

| Item | Where |
|---|---|
| Showing the extracted text, page and section counts, listening time | ST-10 |
| Start from a section or page | ST-11 |
| Saving the document in the library, and the Library list | ST-18 |
| The full list of statuses (Uploaded, Extracting, Ready, Generating...), progress bars, retry | ST-20 |
| Opening a file shared from another app ("Share to Shravya") | Later (PRD 8.2: future) |
| Old Word `.doc`, EPUB, HTML, web pages, pictures, OCR | Later; `.doc` gets the ST-07 message |
| Several files at once | Later (Q5) |
| Changing the 50 MB limit from the screen | Not planned; it is a setting in the code (4.4) |

## 3. Terms

| Term | Meaning |
|---|---|
| **Pick** | Choosing a file in the phone's picker. |
| **Quick checks** | Checks that take well under a second: size and the file's first bytes. |
| **Reading** | Running the extractor on the whole document (ST-02 to ST-04), in the background. |
| **Result** | What reading ends with: ready to use, or one of the ST-07 messages. |
| **Imported document** | A document the app has its own copy of, ready for the next step. |

## 4. Requirements

### 4.1 The Home card

- The card from the mockup: title "Turn a document into audio", the line
  "Pick a file, choose a voice, listen.", chips **PDF**, **DOCX**, **TXT**
  and "up to 50 MB", and two buttons: **Choose a file** and **Paste text**.
- The "Coming soon" line from ST-08 goes away.
- Both buttons have screen-reader labels and are at least 48 × 48.

### 4.2 Choosing a file

- "Choose a file" opens the phone's own picker (Android's file picker, the
  iOS Files app), showing only PDF, Word (.docx) and text files, where the
  phone allows that filter.
- Files from cloud storage (Google Drive, iCloud) work if the picker can
  hand them over.
- If the user closes the picker without choosing, nothing happens.
- The app asks for no storage permission: the picker gives access to the
  one file chosen.

### 4.3 The import screen

Opens in the Home tab after a pick. It shows:
- the **file name**, as the phone gives it;
- the **size**, in KB or MB ("2.4 MB");
- the **type** the app found: "PDF", "Word document" or "Text file";
- the result of the quick checks (4.4);
- **Remove**: drops the file and goes back to Home;
- **Continue**: starts reading (4.5). Shown only when the quick checks pass.

Back (button or gesture) does the same as Remove.

### 4.4 Quick checks

Done straight after the pick, before Continue:

| Check | Result |
|---|---|
| Larger than the limit (50 MB, a constant in the code) | "File too large" (ST-07 wording), Continue hidden |
| Empty (0 bytes) | "Nothing to read", Continue hidden |
| The first bytes say PDF, Word or text | Use that type, even if the name says otherwise (ST-07 Q3) |
| Old Word file (`.doc`), or a locked `.docx` (which looks the same) | "Old or protected Word file" (Q3, section 7), Continue hidden |
| A picture, or a ZIP that isn't a Word file | "Not a supported file": "This file isn't a PDF, Word or text file." |
| The file can't be read at all (access lost, cloud file not downloaded) | "Can't open this file": "The app couldn't open this file. Try choosing it again." |

The quick checks take under 1 second for a 50 MB file on the Nord.

### 4.5 Reading the document (Q1)

- After Continue, the import screen shows "Reading your document..." and a
  **Cancel** button. The app stays usable (other tabs work).
- When reading ends:
  - **Ready**: a short confirmation with what was found: "Ready: 120 pages,
    8 sections." (the numbers come from the document map). For now this is
    where the flow ends; ST-10 will open the preview here.
  - **Problem**: the ST-07 message (title, what happened, what to do), with
    **Choose another file**. This covers locked, damaged, scanned, empty and
    unreadable text, and too many pages.
  - **Some pages without text** (ST-07 "readable" with pages listed): Ready,
    with the ST-07 line ("Pages 4 and 9 have no text to read. They will be
    skipped.").
  - **Scanned with a few text pages** (ST-07 Q1): the message, and "Listen to
    the N pages with text" as a choice that leads to Ready.
- Cancel stops reading within 1 second and goes back to the import screen as
  it was before Continue.
- Leaving the app while reading: reading goes on while the app is open in the
  background; if the phone closes the app, the import is lost and the user
  starts again (no error).
- Reading time is what ST-02 to ST-06 measured; this story adds no budget.

### 4.6 Paste text

- "Paste text" opens a screen with a large text box, a **Paste** button that
  fills it from the clipboard, and **Continue**.
- Continue is shown only when there is text other than spaces.
- The pasted text becomes a text document (TXT rules, ST-04, virtual pages)
  and goes through reading (4.5) like a file.
- Its name is the first line, up to 60 characters; "Pasted text" if the first
  line is empty (Q4).
- The limit is the same as for text files (in practice far more than anyone
  pastes). Very long pastes stay smooth to type and scroll in.

### 4.7 Keeping the file (Q2)

- On pick, the app copies the file into its own private storage, so the
  document still works if the original is moved, renamed or deleted, or the
  cloud copy goes offline.
- Remove, Cancel before Ready, or Choose another file deletes the copy.
- Nothing leaves the phone. No file name, size or content is logged or sent.
- Until ST-18 adds the library, a Ready document is kept only until the user
  imports another one or leaves the import flow.

## 5. Edge cases

| Case | Expected |
|---|---|
| A PDF named `report.docx` | Type "PDF"; read as a PDF |
| A file with no extension, plain text inside | Type "Text file" |
| Exactly 50 MB | Accepted; 50 MB + 1 byte is too large |
| A 0-byte file | "Nothing to read" |
| A locked PDF | Quick checks pass (it is a PDF); reading ends with "Protected file" |
| A scanned PDF | Reading ends with "Scanned document" |
| A Google Drive file not on the phone | The picker downloads it, or "Can't open this file" |
| The user picks, then Remove, then picks the same file | Works as the first time |
| Paste of only spaces and new lines | Continue stays hidden |
| A name with Devanagari or emoji | Shown correctly; long names end with "..." in the middle so the extension stays visible |
| Phone storage full while copying | "Not enough space": "Your phone is out of space. Free some up and try again." |
| Dark theme, 200% text, TalkBack | Everything as in ST-08 (labels, 48 × 48, no cut-off text) |

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Widget tests: card buttons, import screen in every state, Remove, Back, Continue, Cancel, each result | All pass |
| Quick checks on the ST-07 broken and renamed files, and on PDF, DOCX and TXT corpus files | 100% as in 4.4 |
| Reading through the app on corpus files (PDF, DOCX, TXT) | Same result as the extractor tests |
| Quick checks, 50 MB file, on the Nord | < 1 s |
| Cancel during reading of the largest corpus PDF, on the Nord | stops < 1 s |
| Copy removed after Remove, Cancel, Choose another file | 100% (test checks the folder) |
| Accessibility guidelines (ST-08 set), both themes, 200% text | Pass on every new screen |
| ST-08 tests and goldens | Still pass (Home golden updated for the new card) |

## 7. Errors

New messages, in ST-07's style (key, title, what happened, what to do):

| Key | Title | What happened / what to do |
|---|---|---|
| `import.notSupported` | Not a supported file | This file isn't a PDF, Word or text file. |
| `import.cantOpen` | Can't open this file | The app couldn't open this file. Try choosing it again. |
| `import.noSpace` | Not enough space | Your phone is out of space. Free some up and try again. |
| `import.oldOrLockedWord` | Old or protected Word file | This file is an older Word file (.doc) or is locked with a password. Open it in Word or Google Docs, remove any password, and save it as .docx. (Q3) |

All other problems use the approved ST-07 messages.

## 8. Acceptance criteria

1. "Choose a file" opens the phone's picker, showing PDF, DOCX and TXT files
   (4.2).
2. The file name, size and type are shown before reading starts (4.3).
3. Files over the limit (50 MB, set in the code) or of other types are
   refused with a clear message (4.4).
4. The user can remove the file before reading (4.3).
5. "Paste text" makes a text document that is read like a TXT file (4.6).
6. After Continue the document is read, and the user sees Ready or the ST-07
   message for the problem; reading can be cancelled (4.5).
7. The app works on its own copy, which is deleted when the import is dropped
   (4.7).
8. The checks in section 6 pass, on Android, and the iOS build compiles (with
   the ST-08 iOS check, after 2027-01-01).

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Should this story read the whole document after Continue (so damaged, locked and scanned files are caught here), or stop at the quick checks and leave reading to ST-10 / ST-20? | **Decided 2026-12-03:** read it here, with Cancel and a simple "Reading your document..." line. The story asks that the user "knows straight away whether it can be used", and locked or scanned files are only found by reading. ST-20 later adds the full statuses and progress. |
| Q2 | Copy the picked file into the app's own storage, or read it where the picker left it? | **Decided 2026-12-03:** copy it. The picker's access can end, and cloud files can vanish. The copy is private and deleted when the import is dropped. Costs the file's size in storage for a moment. |
| Q3 | A password-locked Word file looks like an old `.doc` from its first bytes. Show the `.doc` message, or a message that covers both? | **Decided 2026-12-03:** one message for both: "Old or protected Word file": "This file is an older Word file (.doc) or is locked with a password. Open it in Word or Google Docs, remove any password, and save it as .docx." |
| Q4 | Name of a pasted text: first line, or ask the user? | **Decided 2026-12-03:** first line, up to 60 characters ("Pasted text" if empty). Renaming comes with the library (ST-18). |
| Q5 | One file at a time, or several? | **Decided 2026-12-03:** one at a time. Several adds a queue and statuses, which belong with ST-20. |
| Q6 | Reading needs the PDF engine (PDFium) inside the app, which adds about 5 MB per phone type to the download. Build one APK for all phones (simple, about 65 MB), or one per phone type (about 25 MB each)? | **Decided 2026-12-03:** one APK for now (testing only, nothing published). Split per phone type when the app goes to the store. |
