# ST-09 · Document import and validation: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-03) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-03) |
| **Status** | Android done 2026-12-04; the iOS build waits for 2027-01-01 (with ST-08 H4). See [verification.md](verification.md). |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-09:`.

**Pushing:** ST-09 pushes are asked first and batched (`[skip ci]` on all
but the last). Document-only pushes use no CI minutes.

**(you)** marks steps that need you: an install, a phone, or a judgement call.

---

## A. PC setup (plan 2)

- [x] **A1. (you) C++ tools:** install Visual Studio Build Tools with
  "Desktop development with C++". I give you the exact steps.
  - **Check:** `flutter test` runs in `tools/extract_bench`, and `dart test`
    runs in `packages/shravya_extract` (PDF tests) on the PC.
  - **Done 2026-12-03:** you added "Desktop development with C++" to Visual Studio Community 2026. The bench app's test passes. PDF package: 99 pass, 2 skipped, after one fix: on Windows a non-PDF file gave `pdf.unsupported`, because PDFium reported error 0 (Windows' "last error" value is reset before it is read). Error 0 now means damaged (`pdf.corrupted`), with a unit check. This touches `packages/`: its push must not start the full `extract` run by accident (ask; `[skip ci]`).
- [x] **A2. `CLAUDE.md`:** "Machine limits" updated (PDF tests run locally now).
  - **Check:** read through.
  - **Done 2026-12-03:** "Machine limits" updated.

## B. Packages and limits (plan 3, 4.2)

- [x] **B1. Dependencies** from plan 7 in `app/pubspec.yaml`.
  - **Check:** `flutter analyze` clean; ST-08 tests pass; debug APK builds and
    opens on the Nord (PDFium loads).
  - **2026-12-03:** added; analyze clean, all app tests pass, the debug APK builds. Still to check: it opens on the Nord (done with G3). One clash: `flutter_svg` allows `xml` up to 7.0.1 and the DOCX package asked for ^7.1.0. The DOCX tests (141) and corpus report were the same on 7.0.1, so the DOCX package now asks for ^7.0.1. This touches `packages/` (push with `[skip ci]`, asked first).
- [x] **B2. `ImportLimits.maxBytes`** (50 MB) shared with the extractor
  options.
  - **Check:** unit test: the same value is passed to every extractor.
  - **Done 2026-12-03:** one `ImportLimits.extraction` options value (50 MB, 2,000 pages) for all extractors; `import_limits_test.dart`. E2 uses only this value.

## C. Store and quick checks (plan 4.1, 4.2)

- [x] **C1. `ImportStore`:** create, copy in (or move), write chunks and
  map, delete, clean up leftovers at start; "no space" mapped.
  - **Check:** tests in a temp folder: copy, move, delete, leftovers removed,
    the current Ready one kept, a simulated "no space" error.
  - **Done 2026-12-03:** `import_store_test.dart`, 8 tests. "No space" is OS error 28 on phones (39 and 112 on Windows).
- [x] **C2. `quickCheck`:** the table in plan 4.2.
  - **Check:** tests on real files: corpus PDF, DOCX, TXT; ST-07's renamed and
    broken files; 0 bytes; exactly 50 MB and 50 MB + 1 (sparse files); PNG,
    JPEG; a ZIP of other files; `.doc` and a locked `.docx`; a file that
    can't be opened.
  - **Done 2026-12-03:** `quick_check_test.dart`, 9 tests. Over 50 MB the type is still shown, so the screen can say what the file is.

## D. Messages (plan 4.4)

- [x] **D1. ST-07 messages in the ARB**, one entry per key, plus the 4
  `import.*` messages; one lookup function by key.
  - **Check:** test: every ST-07 key has ARB text equal to the core text; every
    error code and verdict can be looked up; the `import.*` texts match spec 7.
  - **Done 2026-12-03:** `messageText(l10n, message)` in `lib/src/import/message_text.dart` is the one lookup. The ARB has an entry per ST-07 key (shared texts repeated, so each can be translated on its own). The page list ("Pages 4, 9, 12 and 7 more") is 4 entries. `message_text_test.dart` compares every code and 10 verdict shapes with the core text.
- [x] **D2. Other new strings** (card, import screen, paste screen, Ready
  line, buttons, screen-reader labels).
  - **Check:** `flutter gen-l10n`; no-literals test passes.
  - **Done 2026-12-03:** 30 strings. The Home line is now "Pick a file, choose a voice, listen." (the Home golden changes in G2). "50 MB" in the chip comes from `ImportLimits`.

## E. Reading and the controller (plan 4.3, 4.6)

- [x] **E1. `DocumentPicker`** (file_picker, extensions pdf, docx, txt) and a
  fake.
  - **Check:** unit test of the options passed; fake used in widget tests.
  - **Done 2026-12-03:** `document_picker_test.dart`, 5 tests. Android copies the file into the app's cache and gives that path (moved in, not copied twice); a file with only a `content://` link is streamed to a temp file first.
- [x] **E2. `DocumentReader`** (one `IsolateExtractor` per format, sink
  writing into the store, cancel) and a fake.
  - **Check:** real reading on the PC: a corpus DOCX, TXT and PDF to a map and
    chunks on disk that pass ST-01 validation; a locked PDF and a damaged
    DOCX give their codes; cancel deletes the chunks.
  - **Done 2026-12-03:** `document_reader_test.dart`, 8 tests, real isolates. `StoreSink` never throws: a failed write is kept and stops reading through the cancel token (the isolate runner would wait forever on a sink error). The locked PDF is a 1 KB fixture made by `test/import/fixtures/make_locked_pdf.py` (standard library only; no qpdf on the PC); it opens with the password "secret". **Learned:** on Windows PDFium keeps its open error in the OS "last error" value, which Dart resets, so a locked PDF counts as damaged there (the A1 change). Phones and Linux keep the error, so they say "Protected file". The PC test expects "damaged" on Windows only; G3 checks the phone.
- [x] **E3. `ImportController`:** the states of plan 4.3, Remove, Continue,
  Cancel, Choose another file, "Listen to the N pages with text".
  - **Check:** tests with the fake picker and reader: every state and move;
    the folder is gone after Remove, Cancel and Choose another file; picker
    closed without a file changes nothing.
  - **Done 2026-12-03:** `import_controller_test.dart`, 24 tests, plus `pastedTitle`. A refused file is not copied at all. **Spec note:** 4.7 says Cancel deletes the copy, but 4.5 says Cancel returns to the screen as before Continue (which needs the copy). Cancel deletes what reading wrote and keeps the copy; Remove and Back delete it.

## F. Screens (plan 4.5)

- [x] **F1. Home card** as in the mockup, with both buttons.
  - **Check:** widget tests: both buttons labelled and ≥ 48 × 48; "Choose a
    file" calls the picker; "Paste text" opens the paste screen.
  - **Done 2026-12-03:** chips, "up to 50 MB" (from `ImportLimits`), wave bars and both buttons as in the mockup; 3 colours added as tokens. With large text the buttons go one under the other. The ST-08 test "card not tappable" now checks the two buttons.
- [x] **F2. Import screen** in every state, with Back behaviour.
  - **Check:** widget tests for each state's texts and buttons; name with a
    middle ellipsis keeps the extension; size format ("512 KB", "2.4 MB",
    "50 MB").
  - **Done 2026-12-03:** `import_screen.dart`; `import_format_test.dart` (sizes, middle ellipsis) and 8 screen tests. Two strings added: "Opening file..." (while copying) and "Done" (after Ready; ends the flow, as spec 4.7 says).
- [x] **F3. Paste screen.**
  - **Check:** widget tests: Continue hidden for blank text; Paste fills from
    the clipboard; title from the first line (60 characters, "Pasted text"
    when empty); Continue reaches Reading.
  - **Done 2026-12-03:** 4 screen tests; the title rule is tested in E3 (`pastedTitle`). Paste puts the text at the cursor; an empty clipboard shows "There is no text to paste.".

## G. Quality checks (spec 6)

- [x] **G1. Accessibility and large text** on the new screens, both themes
  (the ST-08 test set).
  - **Check:** all pass.
  - **Done 2026-12-03:** `import_accessibility_test.dart`: 6 screens × 2 themes, the 4 guidelines, and 200% text on 360 × 640; the Home card at 200%. One fix: the skipped-pages note was 13 px secondary text and measured 3.01:1 with digits (as the ST-08 version line did); it is now 14 px in the main text colour.
- [x] **G2. Goldens:** Home updated; import screen (Checked, Ready, Problem)
  added, both themes.
  - **Check:** made by CI in H1, checked by eye.
  - **2026-12-03:** test cases added (`import_checked/ready/problem`, light and dark). The Home images change too (the new card). The first images (run 47167923668) showed the chips filling the card, "Paste text" on two lines, and the back arrow as a box (icon font not loaded in tests). Fixed; new images from run 47171089510, checked by eye and committed. Settings images unchanged.
- [x] **G3. `integration_test` on the Nord:** a corpus PDF to Ready; a locked
  PDF to "Protected file"; Cancel on the largest corpus PDF; quick checks on a
  50 MB file.
  - **Check:** passes on the Nord; cancel < 1 s; quick checks < 1 s.
  - **2026-12-03:** written (`integration_test/import_test.dart`; run with `tool/nord_import_test.sh <device>`, which copies a corpus PDF, the locked PDF and the largest corpus PDF to the app's folder on the phone). **Done 2026-12-03 on the Nord:** 4 pass. Corpus PDF to Ready (about 8 s with the first start of PDFium); locked PDF to "Protected file" (so the phone keeps PDFium's error, as expected); Cancel on the 20 MB corpus PDF stopped in 65 ms; quick checks on a 50 MB file took 0 ms. This also shows PDFium loads in the app on the phone (B1). The script now sets `MSYS_NO_PATHCONV=1` (Git Bash turned `/sdcard/...` into a Windows path). `flutter test` removes the app from the phone when it ends.

## H. CI and phone

- [x] **H1. `app.yml`** also runs on the extraction packages' paths. (you)
  First push, asked first; new goldens made and committed (as in ST-08).
  - **Check:** the `app` run is green.
  - **2026-12-03:** `app.yml` now also runs on the 5 extraction package paths. Pushed 2026-12-03 (asked); goldens by hand-started runs 47167923668 and 47171089510; the check run 47173284955 is green. The `extract` run was not started: its two small package changes (PDF error 0, DOCX xml 7.0.1) were tested on the PC only.
- [x] **H2. (you) On the Nord by hand:** pick from Downloads, Files and Google
  Drive; a PDF, a DOCX, a TXT; a scanned PDF; Remove; Paste text; dark theme,
  largest text, TalkBack on the import screen.
  - **Check:** as the spec says. Screenshots sent to you.
  - **Done 2026-12-04:** you checked it all on the Nord: "all fine". The 4 test files in Downloads were deleted afterwards.

## I. Close

- [x] **I1. README** for `app/` (import flow, where files live); `CLAUDE.md`
  status.
  - **Check:** read through.
  - **Done 2026-12-04:** README section "Import (ST-09)"; `CLAUDE.md` status and machine notes.
- [x] **I2. Verification** against spec section 8 in `verification.md`; story
  table updated.
  - **Check:** every criterion met, or (iOS) waiting with the date.
  - **Done 2026-12-04:** criteria 1-7 PASS; 8 PASS on Android, iOS waiting (2027-01-01).
