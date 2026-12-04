# ST-08 · App shell, navigation and theme: Tasks

| | |
|---|---|
| **Spec** | [spec.md](spec.md) (approved 2026-12-03) |
| **Plan** | [plan.md](plan.md) (approved 2026-12-03) |
| **Status** | Done, 2026-12-04 (iOS build passed). |

Work top to bottom. Each task ends with a **Check** that must pass before
ticking it. Commit after each group with the message prefix `ST-08:`.

**Pushing:**
- Document-only pushes (`specs/`, `docs/`, `CLAUDE.md`) use no CI minutes.
- Pushes that touch `app/` or `app.yml` start the Linux `app` run. For ST-08
  **I ask first**, and batch them (`[skip ci]` on all but the last).
- The iOS job is started by hand only, after 2027-01-01, and asked first.

Everything except goldens and iOS runs on this PC. The app has no native
code of its own, so Android builds work here, as the bench app's do.

**(you)** marks steps that need you: a phone, a download, or a judgement call.

---

## A. Project (plan 3, 4.7)

- [x] **A1. Create the app** in `app/` with `flutter create` (org `app`, name `shravya`, Android and iOS only); remove `app/.gitkeep`; set id `app.shravya`, `minSdk 26`, iOS 15.0, display name "Shravya", portrait only; `analysis_options.yaml` as the bench app; `.gitignore` for build output.
  - **Check:** `flutter analyze` clean; `flutter build apk --debug` builds; a starter test passes.
  - **Done 2026-12-03:** made with `flutter create --empty` (no counter app); a one-line smoke test instead. Flutter 3.50 already sets `namespace`, `applicationId` and the iOS bundle id from `--org app --project-name shravya`, version 0.1.0+1, and iOS 15.0. Debug APK built (Gradle about 4 minutes on first run).
- [x] **A2. Packages** from plan 7 added to `pubspec.yaml`; version 0.1.0+1.
  - **Check:** `flutter pub get` works; analyze clean.
  - **Done 2026-12-03:** flutter_riverpod 3.5, go_router 18.1, shared_preferences 2.5, flutter_svg 2.5, package_info_plus 10.2, intl (version pinned by the SDK), flutter_localizations.

## B. Tokens, fonts, theme (plan 4.1, 4.2)

- [x] **B1. (you) Fonts:** download the static font files (Manrope 600/700/800, Inter 400/500/600, Noto Sans Devanagari 400/600) and their OFL licences from the official Google Fonts GitHub repository into `app/assets/fonts/`. I ask before downloading, with file names and sizes.
  - **Check:** files open as fonts (`fc-scan` or a test loading them); total about 1 MB; licences present.
  - **Done 2026-12-03:** Asked 2026-12-03: google/fonts only has variable fonts now, so we use one variable file per family (you approved): Manrope, Inter, Noto Sans Devanagari, 1.68 MB in all, from commit `a3ce071`, with the three OFL files. Source noted in `assets/fonts/README.md`. Every text style sets the weight on the `wght` axis as well as `fontWeight`.
- [x] **B2. Tokens:** `tokens.dart` with `ShravyaColors` (Light, Dark), radii, spacing, text sizes; licences registered with `LicenseRegistry`.
  - **Check:** unit test: every colour equals the spec 4.3 table.
  - **Done 2026-12-03:** `tokens.dart` (colours as a `ThemeExtension`, radii, spacing, text sizes); also on-accent colours and the picture-bar colour from the mockups. Licences registered in `theme/fonts.dart`.
- [x] **B3. `app_theme.dart`:** Light and Dark `ThemeData` from the tokens (colour scheme, text theme with Manrope, Inter and the Devanagari fallback, the extension, bar theme).
  - **Check:** unit tests: each theme has the right brightness, background, card and text colours; headline font is Manrope, body Inter.
  - **Done 2026-12-03:** `app_theme.dart`; `shravyaStyle()` and `withWeight()` set weight and axis together. Tests in `theme_test.dart`.
- [x] **B4. Contrast test:** WCAG ratio for every pair in plan 4.6, both themes.
  - **Check:** all pairs meet AA. **(you)** If one fails, I propose the smallest colour change and you decide before I change it.
  - **Done 2026-12-03:** All 22 pairs pass AA in both themes; no colour changed.
- [x] **B5. Test fonts:** `flutter_test_config.dart` loads the real fonts, so goldens and size checks use them.
  - **Check:** a widget test renders "Shravya श्रव्य" without falling back to the test font.
  - **Done 2026-12-03:** Width test: Manrope 'Shravya' is narrower than the square test font would make it.

## C. Theme choice (plan 4.3)

- [x] **C1. `theme_choice.dart`:** enum, Riverpod controller, read and save with `shared_preferences` (key `theme_choice`); unknown or missing → System; save errors ignored.
  - **Check:** unit tests with a fake store: default System; set Dark is saved; a stored `light` is read; a stored `banana` gives System; a failing save keeps the new choice.
  - **Done 2026-12-03:** `theme_choice.dart`; tests with an in-memory store and with shared_preferences' in-memory platform (`theme_choice_test.dart`).
- [x] **C2. `main.dart` and `app.dart`:** read the choice before `runApp`; `MaterialApp.router` with both themes, `themeMode`, translations; status and navigation bar icon style from the brightness.
  - **Check:** widget tests: a stored `dark` gives a dark first frame; System with platform brightness dark gives dark, and switching the test's platform brightness to light turns the app light without a rebuild from outside.
  - **Done 2026-12-03:** `main.dart`, `app.dart`. Theme animation is off when the phone asks for less motion.

## D. Text (plan 4, spec 4.6)

- [x] **D1. Translation setup:** `l10n.yaml`, `app_en.arb` with every string in the spec (tab names, titles, placeholder lines, Appearance, the 3 options, the 3 hint lines, version line, screen-reader labels).
  - **Check:** `flutter gen-l10n` runs; analyze clean.
  - **Done 2026-12-03:** `l10n.yaml`, `app_en.arb`. The generated file is committed and left out of analysis (Flutter's generator still uses the old `flutter_localizations` names, which give 2 notes).

## E. Shell and navigation (plan 4.4)

- [x] **E1. Icons:** the 4 SVGs copied from the mockup's bottom bar into `assets/icons/`.
  - **Check:** a widget test renders each icon.
  - **Done 2026-12-03:** Icons cut from the Settings mockup's bottom bar by a script.
- [x] **E2. Router and shell:** go_router `StatefulShellRoute` with 4 branches; `NavigationBar` styled from tokens; tap-again scrolls to top; back goes Home, then leaves.
  - **Check:** widget tests: 4 tabs in order with labels; starts on Home; tapping shows each screen; scroll place kept after switching; tap-again goes to the top; back from Library goes Home; back on Home lets the app close.
  - **Done 2026-12-03:** Material 3 `NavigationBar` (no pill behind the selected icon, as in the design). Bar labels stop growing at 1.5x so 4 tabs fit at 200%. Tests in `app_test.dart`.

## F. Screens (plan 4.5)

- [x] **F1. Placeholder card** and **Home** (title with "श्रव्य", the "Turn a document into audio / Coming soon" card).
  - **Check:** widget test: texts present, nothing tappable except the bar.
  - **Done 2026-12-03:** The accent card with the two soft circles from the mockup, no buttons.
- [x] **F2. Library and Voices** placeholders.
  - **Check:** widget tests: title and line present.
  - **Done 2026-12-03:** Placeholder lines in the string file.
- [x] **F3. Settings:** Appearance label, theme picker with the 3 small pictures, hint line, version line.
  - **Check:** widget tests: tapping Dark makes the app dark and saves; each hint line in its case (System hint follows a platform brightness change); semantics: a group "Theme" with 3 choices, one checked; version shows `0.1.0 (1)`.
  - **Done 2026-12-03:** The small pictures' bar corners follow the mockup (3, 4, 2). The version line is weight 500: at 400 its thin digits measured 3.0:1 in Flutter's pixel-based contrast check (the colour itself is 6:1).

## G. Accessibility and quality checks (plan 4.6, 5)

- [x] **G1. Guideline tests** on every screen, both themes: Android and iOS tap target, labelled tap target, text contrast.
  - **Check:** all pass.
  - **Done 2026-12-03:** `accessibility_test.dart`: 4 guidelines × 4 screens × 2 themes pass.
- [x] **G2. Large text and small phone:** every screen at text scale 2.0 on 360 × 640, both themes.
  - **Check:** no overflow errors; all text found.
  - **Done 2026-12-03:** All screens at 200% on 360 × 640, both themes, no overflow; Settings scrolls to the version.
- [x] **G3. No literals:** a test that scans `lib/src/` (outside `theme/`) for colour values, font names and quoted English sentences.
  - **Check:** passes; fails when a literal is added on purpose (then removed).
  - **Done 2026-12-03:** `no_literals_test.dart`, with a self-check that it catches each kind of literal.
- [x] **G4. Golden tests** (tag `golden`, skipped locally): Home and Settings, Light and Dark.
  - **Check:** written; skipped locally; made in CI in H2.
  - **Done 2026-12-03:** `golden_test.dart`, tag `golden`, skipped off Linux. Rendered once locally to check the look against the mockups (not committed).

## H. CI and phone (plan 6, 5)

- [x] **H1. `app.yml`:** Linux job on `app/**` (analyze, test, release APK); hand-started `update-goldens` input; hand-started `app-ios` job.
  - **Check:** YAML reviewed; `actionlint` if available.
  - **Done 2026-12-03:** `app.yml`: `android` job on push and pull request (analyze, tests, release APK as a 7-day artifact; goldens and any failure images uploaded); `ios` job only when started by hand with `ios: true`. No actionlint on this PC; YAML parses. Release APK also built locally (49.7 MB, all CPU types). Needed `kotlin.incremental=false` in `android/gradle.properties`: the project (E:) and the pub cache (C:) are on different drives, which breaks Kotlin incremental builds of plugins.
- [x] **H2. (you) First push** (asked first): CI runs; golden images come back as an artifact; I check them against the mockups, then commit them (second push, asked first).
  - **Check:** the `app` run is green with the goldens in place.
  - **Done 2026-12-03:** see above.
  - **2026-12-03:** pushed with `[skip ci]`; the hand-started goldens run [47137349812](https://github.com/NitheshaShetty/Shravya/actions/runs/47137349812) passed (Linux, 9 minutes) and made the 4 images. They match the mockups and the local renders; committed in `app/test/goldens/`. Push run [47139267527](https://github.com/NitheshaShetty/Shravya/actions/runs/47139267527) green.
- [x] **H3. (you) On the Nord:** release APK installed over adb. Check by hand: tabs, back button, theme choice, System follows the quick-settings dark toggle live, choice kept after closing and after a phone restart, no wrong-theme flash, status bar icons readable, TalkBack reads tabs and theme options, text at the largest size. Cold start median of 5 with `adb shell am start -W`.
  - **Check:** all as the spec says; cold start ≤ 2 s. Screenshots of Home and Settings in both themes sent to you.
  - **Done 2026-12-03:** release APK on the Nord. Tabs, back button, theme choice, System following the dark-mode switch live, Dark kept after closing: all fine. Cold start median 411 ms. Found: status bar icons dark for a moment after a restart (Dark saved, phone light); fixed by setting them in `main()` from the saved choice, checked again on the phone. Launch window now uses the app background colours. adb may not change the font size on this phone, so you checked the largest text, TalkBack and a phone restart by hand: all fine. Screenshots sent.
- [x] **H4. (you) iOS build** after 2027-01-01: start the `app` workflow by hand with `ios: true` (asked first).
  - **Check:** green. Until then, criterion 1 is marked "Android done, iOS waiting".
  - **Done 2026-12-04:** run early, once the repo went public (free minutes). Run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694) green: Linux and the iOS simulator build. The first iOS try waited 15 minutes for a macOS runner and was cancelled; the re-run passed.

## I. Close

- [x] **I1. README** for `app/` (how to run, test, and where the tokens live); `CLAUDE.md` packages and status lines.
  - **Check:** read through.
  - **Done 2026-12-03:** `app/README.md`; `CLAUDE.md` packages and status lines.
- [x] **I2. Verification** against spec section 8, in `verification.md`; story table updated.
  - **Check:** every criterion met or, for iOS, marked waiting with the date.
  - **Done 2026-12-03:** [verification.md](verification.md): all criteria met on Android; criterion 1 waits for the iOS build (H4).
