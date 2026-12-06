# ST-18 · Local library: Spec

| | |
|---|---|
| **Story** | [ST-18](../../docs/story.md#st-18--local-library) |
| **PRD** | 8.8 (Personal Audio Library: sections, what each item shows, search, sort, favourites, delete, rename, storage use), 8.7.1 (entry point 3: "Resume from…" offers the last position, a section or a page; the start point saved with the library item), 9.8 (Library screen) |
| **Design** | [design/README.md](../../design/README.md): `Library` and `LibraryDark` |
| **Depends on** | [ST-17](../ST-17-save-resume/spec.md) (the kept document, the saved place), [ST-09](../ST-09-document-import/spec.md) (import), [ST-11](../ST-11-start-scope/spec.md) (sections and pages, `scope.json`), [ST-12](../ST-12-voice-selection/spec.md) (each document's voice), [ST-16](../ST-16-go-to/spec.md) (the Go to sheet, Return) |
| **Used by** | ST-20 (processing status and errors), ST-23 (library sync) |
| **Status** | Spec approved, 2026-12-06 |
| **Next** | plan.md, after this spec is approved |

## 1. Why

Today Shravya keeps one document: a new import throws the last one away,
with its place. People listen to more than one thing: a report for work,
a book in the evening. This story keeps every imported document on the
phone, in the Library tab, each with its own place, voice and "Start
from" choice, so the user can find one, go back to it where they left
off, mark the ones they care about, and delete the rest.

## 2. Scope

**In:**
- **Many documents:** every document that becomes Ready stays until the
  user deletes it (4.1).
- **One open document at a time:** the one the preview, the player, the
  listening bar and Home's card show. Opening another from the Library
  makes it the open one (4.2).
- **The Library tab** from the mockup: the list, with the title, type,
  date added, voice, place (section and page), progress and status (4.3).
- **Filters** All, Processing, Completed, Favorites; **sort** by recently
  added or recently played; **search** by title (4.4).
- **Each item's actions:** Resume from… (the last place, a section or a
  page), Rename, Favourite, Delete with a confirmation (4.5).
- **Storage use:** how many documents and how much space, at the end of
  the list (4.3.6).

**Out (later stories):**
- Generated audio, its duration and its "Generating audio" status
  (Phase 3). Shravya reads with the phone's speech engine, so there is
  no audio file to keep.
- Errors and retry for imports that fail, and processing in the
  background (ST-20). The Processing filter shows the one import being
  read now (4.4.2).
- Sync across devices and an account (ST-23).
- Folders, tags, sorting by title, choosing many items at once.
- Thumbnails of the first page: the type badge stands in, as in the
  mockup.

## 3. Terms

- **Library item:** a document kept on the phone, with its files, its
  saved place (ST-17), voice (ST-12), "Start from" choice (ST-11), the
  date added, the date last played, its title and whether it is a
  favourite.
- **Open document:** the library item the preview, the player and Home
  show. ST-17's "kept document" becomes this.
- **Title:** the document's title (ST-10: the map's title, or the file
  name); after a rename, the new name.

## 4. Requirements

### 4.1 Keeping many documents

1. When an import becomes Ready (ST-09), the document is added to the
   library and becomes the open document. Earlier documents stay.
2. **"Done" on the import screen** no longer deletes the document: it
   closes the import screen, and the document stays in the library.
   (Today "Done" deletes it; with a library, Delete does that.)
3. **An import that is not Ready** (cancelled, failed, closed mid-way)
   leaves nothing in the library, and its files are removed at the next
   start, as today.
4. **After an update from ST-17**, the kept document becomes the first
   library item, with its place, voice and choice; its date added is the
   day its folder was made.
5. **At start**, an item whose files are missing or cannot be read is
   left out and its files removed, without a message (as ST-17 4.1.4).
   The others are kept.
6. The same file imported twice makes two items. (Shravya can't be sure
   two files are the same document; the user can delete one.)

### 4.2 The open document

1. **Tapping an item** in the Library opens its preview and makes it the
   open document. Home's "Continue listening" card, the listening bar,
   the player and the lock screen then show it.
2. **Opening another document while one is read** stops the reading
   (the place is saved, as on Stop) and opens the new one, idle at its
   saved place.
3. **After a restart**, the open document is the one that was open when
   the app closed, as in ST-17.
4. **Deleting the open document** stops reading if it was read; Home
   then has no card, and the preview, player and bar close, until another
   item is opened or imported.

### 4.3 The Library tab

As in the `Library` mockup, in both app themes.

1. **Header:** "Library", and the sort button on the right, showing the
   sort in use ("Recently played").
2. **Search field:** "Search your documents" (4.4.4).
3. **Filter chips:** All, Processing, Completed, Favorites (4.4.2). One
   is chosen; All at first.
4. **Each item** (a card):
   - the **type badge**: PDF, DOCX or TXT;
   - the **title**, up to two lines;
   - the **place and voice:** "3. Pricing, page 42 of 120 · Aditi" (no
     sections: "Page 42 of 120"; DOCX and TXT page words as ST-10); with
     a "Section only" or page range choice, the choice instead: "Pages
     10 to 25 only · Aditi", "3. Pricing only · Aditi" (PRD 8.8: "the
     selected scope when a section or page range was chosen"); never
     played: "Not started · 120 pages · Aditi";
   - a **star** when it is a favourite;
   - a **progress bar:** the place's page out of the page count (of the
     choice's pages, for a section or a range); full and green when
     finished;
   - the **status line:** "Resume from 3. Pricing" (or "Resume from page
     42" with no sections), "Not started", "Completed", or for the
     import being read "Reading the document…"; and on the right, the
     **date added**: "Added 5 Dec" ("Added today", "Added yesterday";
     the year when it is not this year);
   - the open document is marked "Open" (a small label after the title)
     so the user can see which one Home and the player show.
5. **An empty library:** a short message, "Your documents will appear
   here", and a "Choose a file" button that starts an import (ST-09).
   No filter or sort shows then. An empty filter or search: "No
   documents match", with "Show all" to clear it.
6. **Storage use**, under the last item: "4 documents · 38 MB on this
   phone". Small, in the secondary text colour.

### 4.4 Finding a document

1. **Sort** (the header button): a menu with **Recently played**
   (the default) and **Recently added**. Recently played puts the items
   never played last, newest added first. The choice is kept across
   restarts.
2. **Filters:**
   - **All:** every item.
   - **Processing:** the import being read now, if any (an import runs
     on the import screen, as in ST-09; the user may switch to the
     Library while it runs). Empty most of the time.
   - **Completed:** items listened to the end (the saved place is
     finished, ST-17 4.2.4).
   - **Favorites:** starred items.
3. Filter, sort and search work together.
4. **Search:** matches the title, any part of it, ignoring case and
   accents ("resume" finds "Résumé"). The list changes as the user
   types. A clear button empties the field. The search is not kept
   across restarts.

### 4.5 An item's actions

A "More" button on each item (and a long press) opens a menu: **Resume
from…**, **Rename**, **Add to favourites** / **Remove from favourites**,
**Delete**.

1. **Resume from…** opens a sheet with three choices:
   - **"Last position: 3. Pricing, page 42"** (or "Start: page 1" when
     never played; "From the start" when finished): opens the player and
     reads from the saved place, as Home's Play does (ST-17 4.3);
   - **Section:** ST-16's section list;
   - **Page:** ST-16's page field.
   A section or page opens the player and reads from there, **as a Go to
   from the saved place** (ST-16): "Return to where you were" is offered,
   and the saved place moves only once the user keeps listening at the
   new place. The choice in the preview ("Start from", ST-11) does not
   change.
2. **Rename:** a dialog with the title, selected, and Save / Cancel. The
   new title shows everywhere the title shows: the Library, Home's card,
   the preview, the player and the lock screen. An empty name is not
   allowed ("Enter a name"); up to 120 characters. The file name and
   the document itself do not change.
3. **Favourite:** stars or unstars the item at once; a short message
   ("Added to favourites") with no undo, since doing it again undoes it.
4. **Delete:** a confirmation, "Delete "Q3 Product Spec"? Its text, its
   place and its settings are removed from this phone." with **Delete**
   and **Cancel**. Delete removes the item and all its files at once.
   There is no undo and no trash.

### 4.6 What each item keeps

Each item keeps, across restarts: its files (map and chunks, as today),
its saved place and scope (ST-17), its voice (ST-12), its "Start from"
choice (ST-11), its title (after a rename), favourite, date added and
date last played (the last time reading started on it).

## 5. Edge cases

- **Many items** (say 200): the list scrolls smoothly and opens fast;
  only what the list shows is read at start, not every map.
- **A long title:** two lines, then "…"; the full title goes to a screen
  reader.
- **A document deleted while its import screen is open:** cannot happen;
  the import isn't an item until Ready.
- **The phone is full** when an import ends: as ST-09 (its message); the
  library is unchanged.
- **A rename to the same name as another item:** allowed.
- **Delete during a Go to's Return window** of that document: reading
  stops, the window closes.
- **Pasted text:** the item is "TXT", titled as ST-09 names it.
- **Large text (200%) and small screens:** items wrap; nothing is cut;
  the chips scroll sideways.

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Keeping (unit tests): Ready adds an item and opens it; Done keeps it; not-Ready leaves nothing; the ST-17 kept document becomes an item; broken items left out at start; two imports of one file | As 4.1, every case |
| The open document (unit and widget tests): tapping an item opens it; opening another stops reading and saves its place; restart opens the last one; deleting the open one | As 4.2 |
| The list (widget tests): each line in each state (not started, reading, finished, a section or range choice, no sections, DOCX, TXT, the import being read, favourite, open); dates (today, yesterday, this year, last year); empty library; empty filter; storage line | As 4.3 |
| Finding (unit and widget tests): both sorts, never-played last; each filter; search (part, case, accents); together; the sort kept across restarts | As 4.4 |
| Actions (widget tests): Resume from… (last place, finished, never played, a section, a page, with Return offered); rename (shown everywhere; empty refused; 120 characters); favourite; delete (confirm, cancel; the open one) | As 4.5 |
| A start with 200 items | The Library shows in under 1 s on the Nord |
| Accessibility (ST-08 set), both app themes, 200% text on 360 x 640 | Pass on the Library (items, empty, menu, sheet, dialogs) |
| Goldens | The Library with items, the empty Library, the Resume from… sheet; light and dark |
| On the Nord by hand | Import three documents, switch between them, resume each where it was; rename, favourite, delete; TalkBack |
| ST-08 to ST-17 tests and goldens | Still pass (the ST-09 "Done" test changes to the new rule) |

## 7. Errors

- An item that can't be opened when tapped (its files gone since the
  start): "This document can't be opened. Delete it?" with Delete and
  Cancel.
- A rename or favourite that can't be saved: "Couldn't save the change."
  The item is shown as before.
- A delete that can't remove every file: the item is removed from the
  list anyway, and the files are tried again at the next start.

## 8. Acceptance criteria

1. The Library shows each document's title, type, date added, voice,
   progress (section and page) and status (4.3).
2. Filters All, Processing, Completed and Favorites, and sorting by
   recently added or recently played, work (4.4).
3. Search by title, rename, favourite, and delete with a confirmation
   work (4.4, 4.5).
4. "Resume from…" offers the last position, a section or a page (4.5.1).
5. The checks in section 6 pass on Android, and the iOS build compiles.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | What does "Completed" mean, with no generated audio? | **Listened to the end** (the saved place is finished). The mockup's "Completed" is for generated audio (Phase 3); for reading aloud, "finished listening" is the useful filter. In Phase 3 it can also mean "audio ready". |
| Q2 | What does "Processing" show? | **The import being read now, if any.** Imports run one at a time on the import screen, so this is empty most of the time. ST-20 adds background processing and failed imports. |
| Q3 | Does "Done" on the import screen still delete the document? | **No: it keeps it.** With a library, Delete is the way to remove a document, with a confirmation. Losing a document by tapping "Done" would surprise people. |
| Q4 | A section or page from "Resume from…": a new "Start from" choice, or a Go to? | **A Go to from the saved place** (ST-16), with "Return to where you were". The PRD says a jump must not discard the resume position. A new "Start from" choice is still made in the preview. |
| Q5 | Which document does Home's card show? | **The open document:** the last one opened or imported. One card, as in ST-17; a list of recent documents on Home can come later. |
| Q6 | Delete: undo or confirmation? | **Confirmation, no undo** (the story asks for a confirmation). The files are removed at once, so space is freed when the user expects. |
| Q7 | Is there a limit on how many documents? | **No limit in ST-18.** The storage line shows the space used. Plan limits (PRD 8.14) come with accounts. |
| Q8 | Where is the library list kept? | **Each item's own folder** holds its details (a small file next to `ready.json`); the list is read from the folders at start. No separate index that could disagree with the folders. (A plan detail; listed so it can be questioned.) |
