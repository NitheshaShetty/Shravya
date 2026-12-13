# Shravya: working notes

Shravya turns documents (PDF, DOCX, TXT) into audio. The PRD is `docs/PRD_v1.2.md`, and the stories are in `docs/story.md`. The folder is spelled `Shraya`; the GitHub repo is `NitheshaShetty/Shravya` (public since 2026-12-04).

## How work is done

- **One story at a time, spec-driven.** For each story: `specs/ST-XX-*/spec.md`, then `plan.md`, then `tasks.md`, each approved by the user before the next is written. Progress is ticked in `tasks.md`, with a short dated note on anything learned.
- Commit after each task group, with the message prefix `ST-XX:`.
- **Pushing:** for ST-02, ST-03 and ST-06 the user allows pushing to `main` freely (CI does the testing); say so in the reply each time. For other stories, ask first. Releases and issue changes are always asked.
- Writing style for docs: plain, short sentences, no jargon.
- **Commit email:** commits use the GitHub noreply address (set in this repo's git config). Never commit with the personal email. History was rewritten on 2026-12-03 to remove it; commit IDs from before that date changed (notes were updated).
- **Public repo:** made public on 2026-12-04, by the user's choice, before GitHub Support purged the old commits: old commit IDs (for example `e65547c`) still show the personal email until Support does. Never push the backup bundle with the old history. Anything pushed is public: no secrets, no personal data.

## Status

- ST-01 (document map contract), ST-02 (PDF), ST-03 (DOCX), ST-04 (TXT extraction), ST-05 (section detection), ST-06 (text cleanup) and ST-07 (empty, image-only and corrupted files) are **Done**. ADR 0001 (extraction on the device) is confirmed.
- ST-08 (app shell, navigation and theme), ST-09 (document import and validation) and ST-10 (extracted text preview) are **Done** (iOS build passed 2026-12-04). ST-11 (start from section, page or range) is **Done** (2026-12-05; iOS build passed; TalkBack checked on the Nord, for ST-10 too). ST-12 (voice selection and preview) is **Done** (2026-12-05; checked on the Nord, TalkBack too). ST-13 (reading with the phone's speech engine: chunks, position, speed, the listening bar) is **Done** (2026-12-05; iOS build passed; checked on the Nord, TalkBack too). ST-14 (the player screen: jumps, Text and Wave views) is **Done** (2026-12-05; iOS build passed; checked on the Nord, TalkBack too). ST-15 (background, lock screen, headset buttons, interruptions) is **Done** (2026-12-06; iOS build passed, not tried on an iPhone; checked on the Nord, TalkBack too; the Pixel not checked). ST-16 (Go to a section or page while listening, Return to where you were, the resume position) is **Done** (2026-12-06; iOS build passed; checked on the Nord, TalkBack too). ST-17 (save and resume the listening place, the "Continue listening" card on Home) is **Done** (2026-12-06; Stop now keeps the place; iOS build passed; checked on the Nord, TalkBack too, and 10 of 10 kills with adb). ST-18 (the local Library: every document kept, one open; filters, sort, search; rename, favourite, delete; Resume from…) is **Done** (2026-12-06; iOS build passed; checked on the Nord, TalkBack too; 200 items start in 0.5 s on the Nord). ST-19 (the sleep timer: minutes, End of section, Custom; the voice fades sentence by sentence) is **Done** (2026-12-08; iOS build passed; checked on the Nord, TalkBack too, and 5 of 5 with the screen locked). ST-20 (processing status and errors: the reading progress, Cancel with Read again, Try again, and a message when reading ends on another tab) is **Done** (2026-12-13; iOS build passed; checked on the Nord, TalkBack too). ST-26 (Get more voices: "Don't see your language?" at the end of the voice lists; the button opens the speech engine's download screen) is **Done** (2026-12-13; iOS build passed; checked on the Nord, TalkBack too). ST-25 (privacy policy in Settings, documents out of backups, CI permission guard) is **built** (2026-12-13; CI and iOS build green); waiting on the policy's publisher name, contact email and date (C4) and a TalkBack check on the Nord. ST-21 to ST-24 (backend, accounts) moved later, to come with the first AI feature. ST-12's samples now speak ten more Indian languages (2026-12-12; Tamil, Bengali and Kannada checked on the Nord).
- `pdf-linux.yml` (started by hand) runs the PDF tests, corpus report and fuzz on Linux only: far cheaper than the full `extract` run. Pushing with `[skip ci]` and then starting it saves Actions minutes.

## Packages

- `packages/shravya_contracts`: the ST-01 document map, validation.
- `packages/shravya_extract_core`: Extractor interface, isolate runner, text helpers, chunking, corpus scoring. Pure Dart.
- `packages/shravya_extract`: PDF extractor (PDFium via `pdfium_dart`, native build).
- `packages/shravya_extract_docx`: DOCX extractor. Pure Dart (`archive`, `xml`).
- `packages/shravya_extract_txt`: TXT extractor, virtual pages. Pure Dart, no outside packages.
- `tools/extract_bench`: Flutter app that benchmarks extraction on phones.
- `app/`: the Shravya Flutter app (ST-08): 4 tabs, design tokens in `lib/src/theme/`, theme choice, English strings in `lib/l10n/`; document import in `lib/src/import/` (ST-09); text preview in `lib/src/preview/` (ST-10); the "Start from" card in `lib/src/start_from/` (ST-11); voices in `lib/src/voices/` (ST-12, `flutter_tts`); reading in `lib/src/reading/` (ST-13); the player in `lib/src/player/` (ST-14); background and lock screen in `lib/src/background/` (ST-15, `audio_service`, `audio_session`, `just_audio`); Go to and Return in `lib/src/go_to/` (ST-16); the kept document and the saved place in `lib/src/resume/`, the "Continue listening" card in `lib/src/home/` (ST-17); the Library in `lib/src/library/` (ST-18; the open document is `openDocumentProvider` in `lib/src/resume/kept_document.dart`); the sleep timer in `lib/src/sleep/` (ST-19); the privacy policy screen and the iPhone backup mark in `lib/src/privacy/` (ST-25; the policy's app copy `assets/privacy_policy.md` must equal `docs/privacy-policy.md`; the release permission list is `tool/allowed_permissions.txt`); the reading progress in `lib/src/import/reading_progress.dart` and the away message in `lib/src/shell/app_shell.dart` (ST-20); "Get more voices" in `lib/src/voices/get_voices.dart` (ST-26). Riverpod, go_router. Tests run locally; goldens on Linux CI only (`app.yml`, Linux on push to `app/` or the extraction packages, iOS by hand). Phone tests: `app/tool/nord_import_test.sh`, `app/tool/nord_preview_speed.sh`, `app/tool/nord_voices_test.sh`, `app/tool/nord_reading_test.sh`, `app/tool/nord_player_test.sh`, `app/tool/nord_background_test.sh`, `app/tool/nord_library_speed.sh`, `app/tool/nord_sleep_test.sh` (profile mode, `flutter drive`; each removes the app from the phone, so reinstall the release APK after).

## Machine limits (Windows dev PC)

- Visual Studio Community 2026 with the C++ workload (added 2026-12-03, ST-09 A1). `dart test` in `packages/shravya_extract` (PDFium) and `flutter test` in apps that use it now run locally (Windows PDFium build). CI is still the check for Linux and macOS.
- On Windows, PDFium reports a locked PDF as damaged (open error 0: Windows' "last error" value is reset before Dart reads it). Phones and Linux report it right.
- Git Bash turns phone paths like `/sdcard/...` into Windows paths: set `MSYS_NO_PATHCONV=1` for adb commands.
- No qpdf or Python PDF library on the PC. The locked test PDF is made by `app/test/import/fixtures/make_locked_pdf.py` (standard library only).
- No Microsoft Word and no LibreOffice locally. LibreOffice runs in CI (`docx-render`, `docx-libreoffice` workflows).
- No Mac. iOS is checked by running the same code on macOS in CI.
- Large pushes: `git -c http.version=HTTP/1.1 push`, in small commits.
- Python run with `-I` ignores `PYTHON*` variables: set output encoding inside the script (`sys.stdout.reconfigure(encoding='utf-8')`).

## CI quirks

- **Actions minutes:** free on standard runners since the repo went public (2026-12-04), macOS included. Before that, the private repo had 2,000 a month and ran out on 2026-12-04. Still avoid wasted runs: pushes that touch `packages/` or `corpus/` start the full `extract` run (macOS included). Pushes to `specs/`, `docs/` and `CLAUDE.md` start nothing.

- This account gets **one macOS runner at a time**. A queued macOS job is cancelled after 15 minutes without running. `extract.yml` therefore has one combined `macos` job. Avoid starting two macOS jobs at once, and cancel superseded runs.
- `bench-ios` (iOS simulator build) has not got a runner since ST-03 started. Re-run it by hand when nothing else is queued.
- The PDFium build hook downloads binaries from GitHub and sometimes gets HTTP 403 (seen on macOS, 2026-12-02). Re-run the failed job (`gh run rerun <id> --failed`); it is not a code fault.
- Creating a release tag starts every workflow again on that tag. Cancel those duplicate runs (they hold the macOS runner).
- `packages/shravya_extract/dart_test.yaml` sets `concurrency: 1`: PDFium is process-global and crashed when test files ran in parallel.

## Phones

- OnePlus Nord AC2001 (reference phone, Android 12) and Pixel 10a.
- adb wireless debugging over the PC hotspot (192.168.137.x). adb is at `%LOCALAPPDATA%\Android\Sdk\platform-tools`. The Nord is paired.
- Without the PC: attach the release APK to a temporary GitHub pre-release, the user installs it and sends a screenshot, then delete the release and its tag.
