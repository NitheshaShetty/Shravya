# Shravya: User Stories

Source: [PRD v1.2](PRD_v1.2.md). Designs: [design/](../design/README.md). Board: GitHub Project "Shravya".

Stories are ordered in the sequence we build them: the document extraction core first, then the on-device app slice (native TTS, no server), then the backend. We take them **one at a time** using Spec-Driven Development.

## How we work (SDD)

For each story, in order:

1. **Spec**: write `specs/ST-XX-<name>/spec.md`. Covers what and why: scope, out of scope, user-visible behaviour, acceptance criteria, edge cases, open questions. No implementation detail. Review and agree before moving on.
2. **Plan**: write `plan.md` in the same folder. Covers how: architecture, packages, data shapes, files touched, risks, test approach.
3. **Tasks**: write `tasks.md`. Small, ordered, checkable steps, each with its own test or check.
4. **Implement**: work through the tasks. Tests first where practical.
5. **Verify**: check every acceptance criterion in the spec. Then mark the story Done here and close its GitHub issue.

A story does not start until the one before it is Done, unless it is marked as able to run in parallel.

**Status:** `Not started` · `Spec` · `Plan` · `Tasks` · `In progress` · `Done`

## Story index

| ID | Story | Phase | Priority | Depends on | GitHub | Status |
|---|---|---|---|---|---|---|
| ST-01 | Document map and position model contract | 1 | Must | – | – | Done ([spec](../specs/ST-01-document-map-contract/spec.md), [plan](../specs/ST-01-document-map-contract/plan.md), [tasks](../specs/ST-01-document-map-contract/tasks.md)) |
| ST-02 | PDF extraction with page map | 1 | Must | ST-01 | #8 (PDF part done) | Done ([spec](../specs/ST-02-pdf-extraction/spec.md), [plan](../specs/ST-02-pdf-extraction/plan.md), [tasks](../specs/ST-02-pdf-extraction/tasks.md)) |
| ST-03 | DOCX extraction with approximate pages | 1 | Must | ST-01 | #8 (DOCX part done) | Done ([spec](../specs/ST-03-docx-extraction/spec.md), [plan](../specs/ST-03-docx-extraction/plan.md), [tasks](../specs/ST-03-docx-extraction/tasks.md)) |
| ST-04 | TXT extraction with virtual pages | 1 | Must | ST-01 | #8 (TXT part done) | Done ([spec](../specs/ST-04-txt-extraction/spec.md), [plan](../specs/ST-04-txt-extraction/plan.md), [tasks](../specs/ST-04-txt-extraction/tasks.md)) |
| ST-05 | Section detection and fallback | 1 | Should | ST-02, ST-03 | #8 (sections done) | Done ([spec](../specs/ST-05-section-detection/spec.md), [plan](../specs/ST-05-section-detection/plan.md), [tasks](../specs/ST-05-section-detection/tasks.md)) |
| ST-06 | Text cleanup (headers, footers, page numbers) | 1 | Must | ST-02 | #8 | Done ([spec](../specs/ST-06-text-cleanup/spec.md), [plan](../specs/ST-06-text-cleanup/plan.md), [tasks](../specs/ST-06-text-cleanup/tasks.md)) |
| ST-07 | Empty, image-only and corrupted file detection | 1 | Must | ST-02–04 | #7 | Done ([spec](../specs/ST-07-file-detection/spec.md), [plan](../specs/ST-07-file-detection/plan.md), [tasks](../specs/ST-07-file-detection/tasks.md)) |
| ST-08 | App shell, navigation and Light / Dark / System theme | 1 | Must | – | – | Done ([spec](../specs/ST-08-app-shell/spec.md), [plan](../specs/ST-08-app-shell/plan.md), [tasks](../specs/ST-08-app-shell/tasks.md), [verification](../specs/ST-08-app-shell/verification.md)) |
| ST-09 | Document import and validation | 1 | Must | ST-07, ST-08 | #7 | Done ([spec](../specs/ST-09-document-import/spec.md), [plan](../specs/ST-09-document-import/plan.md), [tasks](../specs/ST-09-document-import/tasks.md), [verification](../specs/ST-09-document-import/verification.md)) |
| ST-10 | Extracted text preview | 1 | Must | ST-09 | #9 | Done ([spec](../specs/ST-10-text-preview/spec.md), [plan](../specs/ST-10-text-preview/plan.md), [tasks](../specs/ST-10-text-preview/tasks.md), [verification](../specs/ST-10-text-preview/verification.md)) |
| ST-11 | Start from section, page or range | 1 | Must | ST-05, ST-10 | #9 | Done ([spec](../specs/ST-11-start-scope/spec.md), [plan](../specs/ST-11-start-scope/plan.md), [tasks](../specs/ST-11-start-scope/tasks.md), [verification](../specs/ST-11-start-scope/verification.md)) |
| ST-12 | Voice selection and preview | 1 | Must | ST-08 | #10 | Done ([spec](../specs/ST-12-voice-selection/spec.md), [plan](../specs/ST-12-voice-selection/plan.md), [tasks](../specs/ST-12-voice-selection/tasks.md), [verification](../specs/ST-12-voice-selection/verification.md)) |
| ST-13 | Native TTS engine with chunking and position tracking | 1 | Must | ST-01, ST-12 | #11 | Done ([spec](../specs/ST-13-tts-playback/spec.md), [plan](../specs/ST-13-tts-playback/plan.md), [tasks](../specs/ST-13-tts-playback/tasks.md), [verification](../specs/ST-13-tts-playback/verification.md)) |
| ST-14 | Audio player screen | 1 | Must | ST-13 | #12 | Done ([spec](../specs/ST-14-player-screen/spec.md), [plan](../specs/ST-14-player-screen/plan.md), [tasks](../specs/ST-14-player-screen/tasks.md), [verification](../specs/ST-14-player-screen/verification.md)) |
| ST-15 | Background playback, lock screen and interruptions | 1 | Must | ST-13 | #12 | Done ([spec](../specs/ST-15-background-playback/spec.md), [plan](../specs/ST-15-background-playback/plan.md), [tasks](../specs/ST-15-background-playback/tasks.md), [verification](../specs/ST-15-background-playback/verification.md)) |
| ST-16 | Go to page or section during playback | 1 | Should | ST-11, ST-14 | #16 | Done ([spec](../specs/ST-16-go-to/spec.md), [plan](../specs/ST-16-go-to/plan.md), [tasks](../specs/ST-16-go-to/tasks.md), [verification](../specs/ST-16-go-to/verification.md)) |
| ST-17 | Save and resume listening position | 1 | Must | ST-13 | #13 | Done ([spec](../specs/ST-17-save-resume/spec.md), [plan](../specs/ST-17-save-resume/plan.md), [tasks](../specs/ST-17-save-resume/tasks.md), [verification](../specs/ST-17-save-resume/verification.md)) |
| ST-18 | Local library | 1 | Must | ST-17 | #13 | Done ([spec](../specs/ST-18-library/spec.md), [plan](../specs/ST-18-library/plan.md), [tasks](../specs/ST-18-library/tasks.md), [verification](../specs/ST-18-library/verification.md)) |
| ST-19 | Sleep timer | 2 | Should | ST-14 | #16 | Done ([spec](../specs/ST-19-sleep-timer/spec.md), [plan](../specs/ST-19-sleep-timer/plan.md), [tasks](../specs/ST-19-sleep-timer/tasks.md), [verification](../specs/ST-19-sleep-timer/verification.md)) |
| ST-20 | Processing status and errors | 1 | Must | ST-09 | #14 | Done ([spec](../specs/ST-20-processing-status/spec.md), [plan](../specs/ST-20-processing-status/plan.md), [tasks](../specs/ST-20-processing-status/tasks.md), [verification](../specs/ST-20-processing-status/verification.md)) |
| ST-21 | Backend skeleton and API contract | Later | – | ST-01 | – | Later, with the first AI feature ([draft spec](../specs/ST-21-backend-skeleton/spec.md)) |
| ST-22 | Authentication | Later | – | ST-21 | #6 | Later, with the first AI feature |
| ST-23 | Secure storage and library sync across devices | Later | – | ST-18, ST-22 | #15 | Later, with the first AI feature |
| ST-24 | Usage limits | Later | – | ST-22 | #15 | Later, with the first AI feature |
| ST-25 | Privacy policy and "stays on your phone" | 1 | Must | ST-08 | – | In progress: built and CI green; waiting on the policy's name, email and date, and TalkBack ([spec](../specs/ST-25-privacy/spec.md)) |
| ST-26 | Get more voices | 2 | Should | ST-12 | – | Done ([spec](../specs/ST-26-more-voices/spec.md), [plan](../specs/ST-26-more-voices/plan.md), [tasks](../specs/ST-26-more-voices/tasks.md), [verification](../specs/ST-26-more-voices/verification.md)) |
| ST-29 | Natural Indian voices on the phone | 1 | Must | ST-12, ST-13, ST-15, ST-19, ST-25 | – | Spec drafted ([spec](../specs/ST-29-natural-voices/spec.md)); before ST-27, by choice |
| ST-27 | The first version (1.0): build, test everything, fix | 1 | Must | ST-01–20, ST-25, ST-26, ST-29 | – | Spec drafted ([spec](../specs/ST-27-first-release/spec.md)) |
| ST-28 | The store release (Google Play) | 1 | Must | ST-27 | – | Draft, paused until ST-27 is done ([draft spec](../specs/ST-28-store-release/spec.md)) |

**Moved later (2026-12-13):** Shravya keeps everything on the phone and the
release app has no internet permission, so sign-in, sync, usage limits and
account deletion have nothing to work on yet. ST-21 to ST-24 wait until the
first feature that needs a server (AI voices, summaries or cloning, Phase 3:
API keys may never be in the app, PRD 10). ST-25 became the part that is
needed now: a privacy policy and a clear "your documents stay on this
phone".

Later phases (3 to 5: AI summarization, provider fallback, voice cloning, author voices) are listed under [Backlog](#backlog-later-phases). They get full stories once Phase 1 and 2 ship.

---

## Epic A: Document extraction core

### ST-01 · Document map and position model contract

- **PRD:** 8.3, 8.6, 8.7.1 (Position model)
- **Why first:** every later story (extraction, preview, start-from, TTS, resume, sync) reads or writes these shapes.

**Story:** As the team, we want one agreed data format for an extracted document and for a listening position, so that extraction, playback, resume and sync all speak the same language.

**Acceptance criteria**
- A versioned schema exists for the **document map**: document metadata, ordered text blocks (each with a block ID, text, page number and section ID), the page list (number, label, kind: `pdf` / `approximate` / `virtual`) and the section tree (ID, title, level, start block, start page).
- A versioned schema exists for a **position**: block ID, character offset, page number, section ID and an optional time offset.
- A schema exists for a **listening scope**: whole document, start from a section or page, section only, or page range.
- Sample documents (PDF, DOCX, TXT) have hand-written example JSON that validates against the schemas.
- Open Question 6 (extraction on-device or in the cloud) is decided and recorded.

**Open questions:** Should block text be stored in the map itself or kept separately? Which schema language should we use (JSON Schema, Dart classes, or both)?

### ST-02 · PDF extraction with page map

- **PRD:** 8.3, 8.7.1 (Page definition)

**Story:** As a user, I want the text of my PDF extracted with its real page numbers, so that I can start listening from any page.

**Acceptance criteria**
- Given a text PDF, extraction produces a document map where every block has the correct PDF page number.
- Paragraph order follows the reading order for single-column pages. Multi-column pages are handled reasonably, and known limits are documented.
- Where printed page labels differ from the PDF index (for example roman numerals, or a cover before page 1), both are recorded.
- A 120-page PDF extracts within an agreed time budget on a mid-range phone (budget to be set in the spec).
- Memory stays bounded: pages are processed in a stream, never all at once.

### ST-03 · DOCX extraction with approximate pages

- **PRD:** 8.3, 8.7.1

**Story:** As a user, I want my Word document converted to text with approximate page numbers, so that I can still navigate by page.

**Acceptance criteria**
- Paragraphs and headings are extracted in order. Heading styles are recorded for section detection.
- Explicit page breaks are respected. Other pages are estimated, and every page is marked `approximate`.
- Tables are read row by row in a sensible order, or skipped with a note. Which one is decided in the spec.

### ST-04 · TXT extraction with virtual pages

- **PRD:** 8.3, 8.7.1

**Story:** As a user, I want plain text files split into virtual pages, so that I can jump around long text files.

**Acceptance criteria**
- Text is split into paragraphs on blank lines.
- Virtual pages hold about 400 words each (configurable), break only between sentences, and are marked `virtual`.
- Common encodings are handled (UTF-8, UTF-16, UTF-8 with BOM). Unreadable bytes produce a clear error.

### ST-05 · Section detection and fallback

- **PRD:** 8.3, 8.7.1 (Section detection and fallback)

**Story:** As a user, I want chapters and sections detected automatically, so that I can pick one from a list.

**Acceptance criteria**
- The PDF outline or bookmarks are used when present. Otherwise heading-like lines are detected (font size, weight, numbering).
- DOCX heading styles (Heading 1 to 3) become sections.
- Each section knows its start page.
- When no sections are found, the map says so, so that the UI can hide the section picker and offer page entry instead.

### ST-06 · Text cleanup

- **PRD:** 8.3

**Story:** As a user, I don't want to hear the same header, footer or page number on every page.

**Acceptance criteria**
- Lines repeated at the top or bottom of most pages are detected and flagged as header or footer.
- Standalone page numbers are flagged.
- Flagged text is excluded from speech by default but kept in the map, so that the user can turn exclusion off.
- Hyphenated line breaks are joined ("docu-\nment" becomes "document").

### ST-07 · Empty, image-only and corrupted file detection

- **PRD:** 8.2, 8.3

**Story:** As a user, I want a clear message when a file can't be read, instead of silence or a crash.

**Acceptance criteria**
- Corrupted or password-protected files show a specific, understandable error.
- Files with no extractable text are reported as empty.
- PDFs that are mostly images are reported as "scanned, not supported yet" (OCR is a future phase).
- Image-only pages inside a text PDF are marked, so that playback can skip them (8.7.1 edge case).

---

## Epic B: App slice (on-device, no server)

### ST-08 · App shell, navigation and theme

- **PRD:** 9.1, 9.2, 9.10, 11 (Accessibility). Design: Home, Settings.

**Story:** As a user, I want a clean app with Home, Library, Voices and Settings tabs, and a choice of Light, Dark or System theme.

**Acceptance criteria**
- A Flutter project in `app/` builds and runs on Android and iOS.
- A bottom navigation bar has 4 tabs, with placeholder screens where a story isn't built yet.
- The theme can be set to Light, Dark or System. System follows the phone setting live. The choice is saved.
- Design tokens (colours, fonts, radii) match `design/README.md` in both themes.
- Screen-reader labels are set on navigation and icons, and touch targets are at least 44 px.

### ST-09 · Document import and validation

- **PRD:** 8.2, 9.3. Design: Home, "Convert a document" card.

**Story:** As a user, I want to pick a PDF, DOCX or TXT from my phone and know straight away whether it can be used.

**Acceptance criteria**
- "Choose a file" opens the system picker, filtered to the supported types.
- The file name, size and type are shown before processing starts.
- Files over the configurable limit (50 MB by default) or of unsupported types are rejected with a clear message.
- The user can remove the file before processing.
- "Paste text" creates a TXT-style document.

### ST-10 · Extracted text preview

- **PRD:** 8.3 (Processing behaviour), 9.4. Design: Document preview.

**Story:** As a user, I want to see the extracted text before I listen, so that I can check it read my document correctly.

**Acceptance criteria**
- The preview shows the title, page count (labelled approximate or virtual where that applies), section count and estimated listening time.
- Text scrolls smoothly for long documents, rendered lazily.
- Excluded text (headers, footers) is visibly marked and can be toggled.
- The user can tap any paragraph and choose "Start listening from here".

### ST-11 · Start from section, page or range

- **PRD:** 8.7.1 (all). Design: Document preview.

**Story:** As a user, I want to start from a chosen section or page, or listen to only a section or page range.

**Acceptance criteria** (from PRD 8.7.1)
- A "Start from" control offers Section (a list with page numbers) and Page number.
- Page input is validated against the page count. Out-of-range input shows "Enter a page from 1 to N" and blocks playback.
- The user can play a single section only, or a page range that stops at its end.
- The chosen scope is saved with the library item.
- The section option is hidden when no sections exist (ST-05 fallback).

### ST-12 · Voice selection and preview

- **PRD:** 8.4, 9.5

**Story:** As a user, I want to choose from my phone's voices and hear a sample first.

**Acceptance criteria**
- Lists the installed native voices with name, language and quality where available.
- Plays a short sample on tap.
- A default voice is picked from the document language and what's installed.
- The last chosen voice is remembered. A different voice can be set per document.
- If a saved voice is no longer installed, the user is told and offered an alternative.

### ST-13 · Native TTS engine with chunking and position tracking

- **PRD:** 8.5, 8.7.1 (Position model)

**Story:** As a user, I want long documents read smoothly from any point, without gaps or the app freezing.

**Acceptance criteria**
- Text is fed to the native engine in sentence-aligned chunks. Playback is continuous, with no audible gaps between chunks.
- The current position (block, character offset, page, section) is updated at least every sentence.
- Playback can start from any position from ST-01 and stops at the end of the scope (ST-11).
- Speed is adjustable from 0.5x to 2.0x.
- Image-only pages are skipped, and the user is told.

### ST-14 · Audio player screen

- **PRD:** 8.7, 9.7. Design: Player.

**Story:** As a user, I want a player that shows where I am and gives me the controls I need.

**Acceptance criteria**
- Play/pause, back and forward 15 seconds, previous and next section, speed, and the current section and "Page X of N".
- A Text / Wave switch: Text highlights the sentence being read, Wave shows an animation that pauses with playback. The choice is remembered.
- The Wave animation respects the phone's reduced-motion setting.
- Works in both themes. The player itself stays dark.

**Note:** with native TTS, "15 seconds" is approximated by sentence count. The spec defines exactly how.

### ST-15 · Background playback, lock screen and interruptions

- **PRD:** 8.5, 8.7

**Story:** As a user, I want listening to continue when I lock my phone or switch apps, and to control it from the lock screen or headphones.

**Acceptance criteria**
- Playback continues in the background and with the screen locked, on Android and iOS.
- The lock screen and notification show the title, section and page, with play/pause, skip and stop.
- Bluetooth and headset buttons work.
- Calls and other audio pause playback, and it resumes (or not) according to platform conventions.

### ST-16 · Go to page or section during playback

- **PRD:** 8.7, 8.7.1. Design: Player, "Go to" and "Return to where you were".

**Story:** As a user, I want to jump to another page or section while listening, and get back to where I was.

**Acceptance criteria**
- "Go to" opens the section list and a page input, validated as in ST-11.
- After a jump, "Return to where you were" is offered for a short time (duration set in the spec).
- A jump does not overwrite the saved resume position until the user keeps listening from the new place.

### ST-17 · Save and resume listening position

- **PRD:** 8.7, 8.7.1 (Acceptance criteria), 11 (Reliability)

**Story:** As a user, I want to close the app and come back to exactly where I stopped.

**Acceptance criteria**
- The position is saved on pause, on going to the background, and periodically during playback.
- After the app is killed and reopened, it resumes to within one sentence (PRD 8.7.1 acceptance criterion).
- Home shows "Continue listening" with the section and page.

### ST-18 · Local library

- **PRD:** 8.8, 9.8. Design: Library.

**Story:** As a user, I want all my documents in one place, to find, resume, favourite or delete them.

**Acceptance criteria**
- Shows the title, type, date added, voice, progress (section and page) and status.
- Filters: All, Processing, Completed, Favorites. Sort by recently added or recently played.
- Search by title, rename, mark as favourite, and delete (with confirmation).
- "Resume from..." offers the last position, a section or a page.

### ST-19 · Sleep timer

- **PRD:** 8.7 (Sleep timer)

**Story:** As a user, I want playback to stop by itself after a set time or at the end of a section.

**Acceptance criteria**
- Options: 15, 30, 45 and 60 minutes, end of current section, and a custom duration.
- The time remaining is visible in the player. Playback fades out and stops. The position is saved.

### ST-20 · Processing status and errors

- **PRD:** 8.6 (Processing statuses, Progress display), 9.6

**Story:** As a user, I want to see what the app is doing with my document, and to cancel it if I need to.

**Acceptance criteria**
- Statuses: Uploaded, Extracting text, Ready, Generating, Completed, Failed, Cancelled.
- Progress messages are plain language ("Preparing document...", "Your audio is ready.").
- The user can cancel. A failed step can be retried without starting over.

### ST-26 · Get more voices

- **PRD:** 8.4, 9.5; backlog "more voices" (14)

**Story:** As a user, I want to know that I can download more voices, and to get there in one tap, when my language is not in the list.

**Acceptance criteria**
- The Voices tab says "Don't see your language?" with a "Get more voices" button.
- On Android it opens the speech engine's download screen; on iPhone it says where to add voices.
- A document in a language with no voice offers "Get a [language] voice".
- A voice downloaded meanwhile shows up when the user comes back.

---

## Epic C: Backend and accounts

*Moved later on 2026-12-13 (see the note under the story index). ST-25 is
now a small on-device privacy story; its old text (deleting server data and
the account) returns with ST-22.*

### ST-21 · Backend skeleton and API contract

- **PRD:** 12

**Story:** As the team, we want a backend with an agreed API, so that accounts, sync and limits can be added safely.

**Acceptance criteria**
- The backend stack is chosen and recorded. A skeleton in `backend/` runs locally, with a health check.
- An OpenAPI contract covers library items, document maps (ST-01) and positions.
- Environment config keeps secrets out of the repo. CI runs lint and tests.

### ST-22 · Authentication

- **PRD:** 8.1

**Story:** As a user, I want to sign in with my phone number, email, Google or Apple, so that my library is tied to my account.

**Acceptance criteria**
- Phone OTP, email, Google and Apple (iOS) sign-in.
- Account recovery works.
- What a guest can do before signing in is decided in the spec.

### ST-23 · Secure storage and library sync across devices

- **PRD:** 8.8 (Storage strategy), 10

**Story:** As a user, I want my library and listening positions on any device I sign in to.

**Acceptance criteria**
- Library items, scopes and positions sync between devices. If two devices conflict, the latest position wins.
- Original documents are stored only if retention is enabled (Open Question 4).
- All storage is private to the user, with no public URLs, and all traffic uses HTTPS.

### ST-24 · Usage limits

- **PRD:** 8.14, 18 (Open Questions 1, 2 and 5)

**Story:** As the business, we want configurable free-tier limits that never block basic listening unfairly.

**Acceptance criteria**
- Limits (documents per period, file size, storage) can be configured on the server without an app release.
- Limits count only the content actually converted when a section or range is chosen (pending Open Question 5).
- The user sees remaining usage, and gets a clear message when a limit is reached.

### ST-25 · Privacy policy and "stays on your phone"

- **PRD:** 10, 9.10

**Story:** As a user, I want to know what Shravya does with my documents, and to read it in plain words.

**Acceptance criteria**
- A privacy policy in plain words, true to what the release app does (draft: [privacy-policy.md](privacy-policy.md)), at a public link the stores can use.
- Settings links to it, and says in one line that documents stay on the phone.
- The spec decides whether imported documents are left out of the phone's own cloud backup (Android Auto Backup, iCloud).
- The Play Store "Data safety" answers are written down, matching the policy.

*Old ST-25 (deleting a document's server data, its audio, or the whole account) returns with ST-22, when accounts exist.*

---

## Backlog (later phases)

These get full stories and specs after Phase 1 and 2 ship.

| Phase | Item | PRD |
|---|---|---|
| 2 | Advanced text cleanup, improved language support, more voices | 14 |
| 3 | AI summarization (short, detailed, key points, chapter-wise) | 8.9 |
| 3 | Cloud and AI voices with stored audio segments | 8.5, 8.6 |
| 3 | Multiple AI providers with automatic fallback | 8.11 |
| 4 | Custom voice cloning with consent | 8.10 |
| 5 | Author voices and marketplace | 8.12 |
| – | Subscriptions and payments | 8.14 |
| – | Onboarding screens | 9.1 |
| – | Notifications | 8.13 |
