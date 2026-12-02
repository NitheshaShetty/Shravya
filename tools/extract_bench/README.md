# extract_bench

Phone benchmark for the PDF (ST-02), DOCX (ST-03) and TXT (ST-04)
extractors. It runs each real extractor in its own background isolate, in a
release build, 3 times on each file: 6 bundled PDFs, 4 bundled DOCX files, and
3 TXT files (Moby Dick, bundled; a 500,000-word file and a 49 MB file, both
written on the phone at the start of a run). For each file it reports the
median of:

- time until the first 20-page chunk is ready (budget: 2 s or less);
- total time (budget for 120 pages: PDF 15 s or less, DOCX 10 s or less;
  TXT: 500,000 words in 10 s or less, first chunk 1 s or less);
- peak extra memory while extracting, sampled every 100 ms (budget: 150 MB or
  less).

The budgets are from spec section 4.6. They must pass on the OnePlus Nord 5G,
the reference phone. The Pixel 10a's numbers are recorded too.

## Build

1. Copy the 5 corpus PDFs and 3 corpus DOCX files into `assets/bench/`. They
   are git-ignored here, so the corpus stays the only copy in git. The two
   120-page fixtures are committed. The DOCX fixture is made by
   `dart run tool/make_bench_fixture.dart` in `packages/shravya_extract_docx`.

   ```sh
   cd tools/extract_bench
   for f in acl-n19-1423-bert irs-p17-federal-income-tax \
            usgs-mineral-commodity-summaries-2024 \
            nasa-systems-engineering-handbook libreoffice-7.4-getting-started; do
     cp ../../corpus/pdf/$f.pdf assets/bench/
   done
   for f in LA_Self_Assessment_Tool \
            Climate_Change_Agreements_Operations_Manual__Target_Periods_1_to_6_ \
            work-capability-assessment-handbook-for-healthcare-professionals; do
     cp ../../corpus/docx/$f.docx assets/bench/
   done
   cp ../../corpus/txt/pg2701.txt assets/bench/
   ```

2. Build and install a release APK:

   ```sh
   flutter build apk --release
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

## Run

1. Start capturing the log: `adb logcat -s flutter`
2. Open **Shravya extract bench** and tap **Run**. Keep the screen on and leave
   the phone alone until it finishes, which takes a few minutes.
3. The results show on screen. They are also printed as one JSON line starting
   with `SHRAVYA_BENCH`. Each file has a `format` field (`pdf`, `docx` or `txt`).
   Copy that line into
   `corpus/results/performance.md`.

## iOS

The `bench-ios` workflow builds this app for the iOS simulator on macOS, which
proves PDFium links for iOS. iOS performance is pending until a real iPhone is
available.
