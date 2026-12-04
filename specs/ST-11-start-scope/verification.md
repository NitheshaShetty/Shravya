# ST-11: verification against spec section 8 (task G2)

**2026-12-05.** Tests ran on the PC (295 pass at E1; goldens are skipped
off Linux) and in CI:
- golden run [47396277680](https://github.com/NitheshaShetty/Shravya/actions/runs/47396277680)
  made the 8 new and changed images, checked by eye;
- check run [47397677553](https://github.com/NitheshaShetty/Shravya/actions/runs/47397677553)
  (commit `fe65837`, Linux: analyze, all tests with goldens, release APK);
- iOS run [47401246228](https://github.com/NitheshaShetty/Shravya/actions/runs/47401246228)
  (commit `44cbcd0`, Linux and the iOS simulator build).

Hand checks were done by the user on the OnePlus Nord (Android 12), with a
release build.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | A "Start from" card offers Section (a list with page numbers) and Page | `start_from_view_test.dart` D1: the Section tab lists sections with "p. N" and the button; the Page tab shows the range, the hint and the button. D2: "All sections (N)" opens the full list; a row far down can be chosen; sub-sections are indented. `section_facts_test.dart`: the short list of 5. On the Nord: the LibreOffice guide's 899 sections open in under 1 s and scroll smoothly | PASS |
| 2 | Page input is checked; out of range shows "Enter a page from 1 to N" and blocks the choice | `page_input_test.dart`: below 1, above N, 0, empty, letters, decimals, spaces, an end before the start. D1 "bad pages": the message and a disabled button. A page with no text says where reading really starts. Labels by page kind: PDF, DOCX (approx.), TXT and pasted (virtual), printed labels in the hint. On the Nord: a bad page and a page with no text | PASS |
| 3 | One section only, or a page range that stops at its end | `start_from_card_test.dart`: section, then section only; a page, then a range whose end follows the section; every scope kind matches the ST-01 schema and resolves. D3: "Ends here" on the last block and the scope line ("Plays 3. Pricing only (pages 6 to 8)", "Plays pages 10 to 25", "Plays page 7 only"). On the Nord: a section only and a range | PASS |
| 4 | The scope is kept with the import and shown in the preview (the library from ST-18) | `scope_file_test.dart`: each scope kind is written to `scope.json`, passes the ST-01 schema and reads back the same; the whole document removes the file; a broken file reads as the whole document. `preview_scope_test.dart`: a new choice replaces the old; reset; a failed write keeps the choice for the session. D3: the start block comes on screen with its marker, also deep in a 60-page document | PASS |
| 5 | No Section tab when there are no sections | D1 "no sections": the Page tab only, with the note. Card test: without sections the end page is the last page. On the Nord: a document with no sections | PASS |
| 6 | Section 6 checks pass on Android; the iOS build compiles | Section 6: all rows above. Accessibility (touch targets, labels, contrast) on the card's two tabs with messages, the full list and the scope line, both themes, and 200% text on 360 x 640 (`start_from_accessibility_test.dart`). ST-08 to ST-10 tests and goldens pass; the preview goldens are updated for the card. On the Nord: dark theme, largest text, and TalkBack on the card and a preview paragraph. iOS: run [47401246228](https://github.com/NitheshaShetty/Shravya/actions/runs/47401246228) | PASS |

**Result:** every criterion is met. **ST-11 is Done.**

TalkBack, left over from ST-10, was checked on the Nord too and passed.

## Found and fixed during the checks

- A section's end page was one page late when the next section's page
  began with a running header. Only spoken text now counts (A3).
- In the dark theme the error colour was too dark to read; it is now light
  (E1).
- The disabled button's text was hard to read; it now has its own colours
  (E1).
- Helper, error and message text was too small for the contrast check; it
  is now 14 and 15 px (E1).
- The field outline now meets 3:1 against the card (E1).
- The end field had the same label as its checkbox ("Stop at page"); it is
  now "End page" (E1).
