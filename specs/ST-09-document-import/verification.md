# ST-09: verification against spec section 8 (task I2)

**2026-12-04.** Tests ran on the PC (184 pass; 10 goldens skipped off Linux)
and in CI: golden runs [47167923668](https://github.com/NitheshaShetty/Shravya/actions/runs/47167923668)
and [47171089510](https://github.com/NitheshaShetty/Shravya/actions/runs/47171089510),
and the check run [47173284955](https://github.com/NitheshaShetty/Shravya/actions/runs/47173284955)
(commit `14d53bc`, Linux: analyze, all tests with goldens, release APK). Phone
test (`integration_test`) and hand checks on the OnePlus Nord (Android 12).

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | "Choose a file" opens the picker, showing PDF, DOCX and TXT | `document_picker_test.dart`: the picker is asked for `pdf`, `docx`, `txt`; closing it changes nothing. On the Nord (by you): files picked from Downloads, Files and Google Drive | PASS |
| 2 | Name, size and type shown before reading | `import_screens_test.dart` (checked state, long name keeps its extension); `import_format_test.dart` ("512 KB", "2.4 MB", "50 MB") | PASS |
| 3 | Files over 50 MB or of other types are refused with a clear message | `quick_check_test.dart`: corpus PDF, DOCX and TXT; renamed files; 0 bytes; exactly 50 MB and 50 MB + 1; PNG, JPEG; a ZIP of other files; `.doc` and a locked `.docx`; a file that can't be opened. A refused file is not copied (`import_controller_test.dart`) | PASS |
| 4 | The file can be removed before reading | Tests: Remove and Back go Home and the folder is gone. On the Nord: Remove and the Back gesture | PASS |
| 5 | "Paste text" makes a text document read like a TXT file | Tests: Continue hidden for blank text; Paste from the clipboard; name from the first line (60 characters, "Pasted text" if empty); real reading marks the map `pasted`. On the Nord: paste to Ready | PASS |
| 6 | After Continue: Ready or the ST-07 message; Cancel works | Controller tests for every result (Ready, skipped pages, scanned with and without text pages, empty, unreadable, every error); `message_text_test.dart`: all 13 error codes and 10 verdict shapes match the ST-07 words. Real reading on the PC: corpus PDF, DOCX, TXT pass ST-01 validation on disk. On the Nord: corpus PDF to Ready, locked PDF to "Protected file", Cancel on the 20 MB corpus PDF stopped in **65 ms** | PASS |
| 7 | The app works on its own copy, deleted when the import is dropped | `import_store_test.dart` (copy, move, delete, leftovers, "no space"); controller tests check the folder after Remove, Cancel, Choose another file, Done and a new import | PASS |
| 8 | The checks in section 6 pass on Android; the iOS build compiles | Section 6: all widget tests pass; quick checks on a 50 MB file on the Nord **0 ms** (limit 1 s); Cancel 65 ms (limit 1 s); accessibility guidelines on 6 import screens and the Home card, both themes, 200% text; ST-08 tests and goldens pass (Home golden updated). iOS: the simulator build passed in run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694), 2026-12-04 (commit `f76468e`) | **PASS** |

**Result:** every criterion is met on Android. The story is Done once the iOS
build passes (with ST-08 H4, after 2027-01-01).

**2026-12-04:** the iOS build passed (run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694)), after the repo went
public. Every criterion is met. **ST-09 is Done.**

## Found and fixed during the checks

- On Windows, a PDF that PDFium can't open gave error 0, so it was called
  "unsupported". Error 0 now means damaged (A1). This also means a locked PDF
  shows as damaged on Windows only; the phone and Linux say "Protected file".
- `xml` 7.1 (DOCX package) clashed with `flutter_svg`; the DOCX package now
  accepts 7.0.1, with the same test and corpus results (B1).
- The isolate runner waits forever if the sink throws, so the app's sink
  never throws: a failed write stops reading through the cancel token (E2).
- The skipped-pages note failed the contrast check with thin 13 px digits; it
  is now 14 px in the main text colour (G1).
- The first golden images showed the chips filling the card and "Paste text"
  on two lines; fixed before the images were committed (G2).

## Changes to the spec and plan

- Cancel deletes what reading wrote, not the copy: spec 4.5 says Cancel
  returns to the screen as it was before Continue, which needs the copy.
  Remove and Back delete the copy (E3).
- Two strings were added: "Opening file..." while copying, and "Done" after
  Ready (F2).
- The ST-07 checks of the extraction packages (`extract` workflow) were not
  run in CI for the two small package changes; they were run on the PC.
