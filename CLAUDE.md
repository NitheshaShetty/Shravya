# Shravya: working notes

Shravya turns documents (PDF, DOCX, TXT) into audio. The PRD is `docs/PRD_v1.2.md`, and the stories are in `docs/story.md`. The folder is spelled `Shraya`; the GitHub repo is `NitheshaShetty/Shravya` (private).

## How work is done

- **One story at a time, spec-driven.** For each story: `specs/ST-XX-*/spec.md`, then `plan.md`, then `tasks.md`, each approved by the user before the next is written. Progress is ticked in `tasks.md`, with a short dated note on anything learned.
- Commit after each task group, with the message prefix `ST-XX:`.
- **Pushing:** for ST-02, ST-03 and ST-06 the user allows pushing to `main` freely (CI does the testing); say so in the reply each time. For other stories, ask first. Releases and issue changes are always asked.
- Writing style for docs: plain, short sentences, no jargon.
- **Commit email:** commits use the GitHub noreply address (set in this repo's git config). Never commit with the personal email. History was rewritten on 2026-12-03 to remove it; commit IDs from before that date changed (notes were updated).
- **Going public:** the user decided to make the repo public once GitHub Support has purged the old commits (request sent by the user). Until then it stays private.

## Status

- ST-01 (document map contract), ST-02 (PDF), ST-03 (DOCX), ST-04 (TXT extraction), ST-05 (section detection), ST-06 (text cleanup) and ST-07 (empty, image-only and corrupted files) are **Done**. ADR 0001 (extraction on the device) is confirmed.
- ST-08 (app shell, navigation and theme): done on Android 2026-12-03. Only the iOS build is left: start `app.yml` by hand with `ios: true` after 2027-01-01 (asked first), then mark ST-08 Done. Pushing to `main` for ST-08 needs asking first.
- ST-09 (document import and validation): done on Android 2026-12-04. Only the iOS build is left, in the same hand-started `app.yml` run as ST-08 (`ios: true`, after 2027-01-01, asked first); then mark both Done. Pushing to `main` for ST-09 needs asking first.
- ST-10 (extracted text preview): done on Android 2026-12-04 (verification in `specs/ST-10-text-preview/verification.md`). Only the iOS build is left, in the same hand-started `app.yml` run as ST-08 and ST-09 (`ios: true`, after 2027-01-01, asked first); then mark all three Done. TalkBack was not checked by hand: try it in ST-11's phone check. Pushing to `main` for ST-10 needs asking first.
- `pdf-linux.yml` (started by hand) runs the PDF tests, corpus report and fuzz on Linux only: far cheaper than the full `extract` run. Pushing with `[skip ci]` and then starting it saves Actions minutes.

## Packages

- `packages/shravya_contracts`: the ST-01 document map, validation.
- `packages/shravya_extract_core`: Extractor interface, isolate runner, text helpers, chunking, corpus scoring. Pure Dart.
- `packages/shravya_extract`: PDF extractor (PDFium via `pdfium_dart`, native build).
- `packages/shravya_extract_docx`: DOCX extractor. Pure Dart (`archive`, `xml`).
- `packages/shravya_extract_txt`: TXT extractor, virtual pages. Pure Dart, no outside packages.
- `tools/extract_bench`: Flutter app that benchmarks extraction on phones.
- `app/`: the Shravya Flutter app (ST-08): 4 tabs, design tokens in `lib/src/theme/`, theme choice, English strings in `lib/l10n/`; document import in `lib/src/import/` (ST-09); text preview in `lib/src/preview/` (ST-10). Riverpod, go_router. Tests run locally; goldens on Linux CI only (`app.yml`, Linux on push to `app/` or the extraction packages, iOS by hand). Phone tests: `app/tool/nord_import_test.sh`, `app/tool/nord_preview_speed.sh` (profile mode, `flutter drive`).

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

- **Actions minutes are limited:** 2,000 a month on this private repo, and GitHub counts macOS minutes at 10 times the Linux rate. On 2026-12-03, 90% was used (1,816 minutes); the count resets on 2027-01-01. Until then, start no runs by hand, and batch any push that touches `packages/` or `corpus/` (each one starts the full `extract` run, macOS included). Pushes to `specs/`, `docs/` and `CLAUDE.md` start nothing.

- This account gets **one macOS runner at a time**. A queued macOS job is cancelled after 15 minutes without running. `extract.yml` therefore has one combined `macos` job. Avoid starting two macOS jobs at once, and cancel superseded runs.
- `bench-ios` (iOS simulator build) has not got a runner since ST-03 started. Re-run it by hand when nothing else is queued.
- The PDFium build hook downloads binaries from GitHub and sometimes gets HTTP 403 (seen on macOS, 2026-12-02). Re-run the failed job (`gh run rerun <id> --failed`); it is not a code fault.
- Creating a release tag starts every workflow again on that tag. Cancel those duplicate runs (they hold the macOS runner).
- `packages/shravya_extract/dart_test.yaml` sets `concurrency: 1`: PDFium is process-global and crashed when test files ran in parallel.

## Phones

- OnePlus Nord AC2001 (reference phone, Android 12) and Pixel 10a.
- adb wireless debugging over the PC hotspot (192.168.137.x). adb is at `%LOCALAPPDATA%\Android\Sdk\platform-tools`. The Nord is paired.
- Without the PC: attach the release APK to a temporary GitHub pre-release, the user installs it and sends a screenshot, then delete the release and its tag.
