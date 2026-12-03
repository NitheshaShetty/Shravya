# ST-08 · App shell, navigation and theme: Plan

| | |
|---|---|
| **Spec** | [spec.md](spec.md), approved 2026-12-03 |
| **Status** | Plan approved, 2026-12-03 |
| **Next** | tasks.md, after approval |

## 1. Approach in one paragraph

A new Flutter app in `app/`, made with `flutter create`, on the same Flutter
(3.50.1) and Dart (3.14) as `tools/extract_bench`. All look-and-feel lives in
one `theme/` folder: the tokens, and a Light and a Dark `ThemeData` built from
them. A small Riverpod controller holds the theme choice and saves it with
`shared_preferences`; `main()` reads it before the first frame, so there is no
flash. `MaterialApp.router` gets both themes and the chosen `ThemeMode`;
Flutter then follows the phone's light or dark setting live by itself.
go_router's `StatefulShellRoute` gives the 4 tabs, each with its own stack and
scroll place. All text comes from an English `.arb` file through Flutter's
translation tool. Tests cover behaviour, contrast, touch targets, large text
and (on Linux CI) screenshots.

## 2. Library choices (decided 2026-12-03)

| Need | Package | Why |
|---|---|---|
| Widgets | `material_ui` (as in the bench app) | Flutter's Material widgets. |
| App state | `flutter_riverpod` | Testable, and later stories (library, player, voices) can grow on it without rework. |
| Navigation | `go_router` | Per-tab stacks with `StatefulShellRoute`, Android back, ready for deeper screens (Preview, Player). |
| Save the theme | `shared_preferences` | Small key-value store on the phone. Survives restarts and updates. |
| Bar icons | `flutter_svg` | Draws the 4 icons from the mockups exactly. |
| App version | `package_info_plus` | Shows the version in Settings. |
| App text | `flutter_localizations` + `intl` (from the Flutter SDK) | Standard translation files (Q5). |

All are maintained by the Flutter team or widely used. No package sends data
anywhere.

## 3. Layout

```
app/
  pubspec.yaml            name shravya, version 0.1.0+1
  l10n.yaml               translation tool settings
  analysis_options.yaml   flutter_lints, as in the bench app
  assets/
    fonts/                Manrope, Inter, Noto Sans Devanagari (static weights) + OFL licence
    icons/                home.svg, library.svg, voices.svg, settings.svg (from the mockups)
  lib/
    main.dart             reads the saved theme, then runApp
    l10n/app_en.arb       all English text, with keys
    src/
      app.dart            MaterialApp.router: themes, theme mode, translations
      router.dart         go_router: StatefulShellRoute with 4 branches
      theme/
        tokens.dart       colours (Light, Dark), radii, spacing, text sizes
        app_theme.dart    builds ThemeData for each brightness from the tokens
        theme_choice.dart Riverpod controller: read, change, save the choice
      shell/
        app_shell.dart    the bottom bar, back button, tap-again-to-top
        tab_scroll.dart   one ScrollController per tab
      home/home_screen.dart
      library/library_screen.dart
      voices/voices_screen.dart
      settings/
        settings_screen.dart
        theme_picker.dart the 3 options with their small pictures
      widgets/placeholder_card.dart
  test/
    flutter_test_config.dart  loads the real fonts for tests
    ...
  android/, ios/          from flutter create, then edited (4.7)
```

`app/.gitkeep` is removed. `backend/` is untouched.

## 4. Key design

### 4.1 Tokens (spec 4.3)

- `ShravyaColors` is a `ThemeExtension` with every colour in the spec's table,
  one `light` and one `dark` constant. Screens read it as
  `context.colors.card` (a small extension), never a `Color(...)` value.
- The Material `ColorScheme` is filled from the same tokens (surface = card,
  primary = accent, and so on), so plain Material widgets also match.
- `ShravyaRadii` (12, 18, 24, round) and `ShravyaSpace` (4, 8, 12, 16, 20,
  24) are constants.
- `TextTheme`: Manrope for display and headline styles (screen title 28/800),
  Inter for body, label and title styles. Noto Sans Devanagari is a fallback
  font on every style, so Devanagari text always shows in it.
- A test fails if any file under `lib/src/` other than `theme/` contains a
  colour literal or a font name.

### 4.2 Fonts (spec 4.3, Q2)

Static font files from the official Google Fonts repository on GitHub (SIL
Open Font License), only the weights the design uses: Manrope 600, 700, 800;
Inter 400, 500, 600; Noto Sans Devanagari 400, 600. About 1 MB in all. The
licence text is added to Flutter's licence list, so it shows in the standard
"Licences" page. Downloading these files is a task step, asked first.

**Changed 2026-12-03 (B1, approved):** the repository now has only variable
fonts, one file per family holding every weight (1.7 MB in all). Each text
style sets the weight on the font's `wght` axis.

### 4.3 Theme choice (spec 4.4)

- `ThemeChoice` enum: `light`, `dark`, `system`. Saved as the string under the
  key `theme_choice`. Missing or unknown value → `system`.
- `main()` calls `WidgetsFlutterBinding.ensureInitialized()`, reads the
  stored value with `SharedPreferencesWithCache`, and passes it to the
  provider as its first value. The first frame uses it: no flash.
- Changing the choice updates the provider at once, then saves in the
  background. A save error is ignored (the choice still applies this session).
- `MaterialApp.router(themeMode: ...)` maps the choice to `ThemeMode`. With
  `system`, Flutter listens to the phone's brightness itself, so a sunset
  switch is followed live.
- The hint line under the picker reads the phone's brightness from
  `MediaQuery.platformBrightnessOf(context)`, so it updates live too.
- Theme changes use Flutter's default short animation, turned off when the
  phone asks for less motion (`MediaQuery.disableAnimations`).
- Status and navigation bar icons: an `AnnotatedRegion<SystemUiOverlayStyle>`
  at the shell, light or dark icons from the current brightness. Edge-to-edge
  on Android, with the bar colours from the tokens.

### 4.4 Navigation (spec 4.2)

- `StatefulShellRoute.indexedStack` with branches `/home`, `/library`,
  `/voices`, `/settings`. The app starts at `/home`. `IndexedStack` keeps each
  tab's screen alive, so scroll places are kept.
- The bar is Material 3 `NavigationBar`, styled from the tokens: bar colour,
  a top border, the accent for the selected tab, the secondary text colour for
  the others, labels always shown, the SVG icons tinted with the same colours.
  Its 4 destinations each take a quarter of the width and are 80 high, well
  above 48 × 48.
- Tap again: if the tapped tab is already open, its `ScrollController`
  scrolls to the top (animated, or a jump when motion is reduced).
- Back: a `PopScope` at the shell. If the open tab has a page on its own
  stack, pop it (none yet). Otherwise, if the tab isn't Home, go to Home.
  On Home, let the system close the app.

### 4.5 Screens (spec 4.2, Q3)

- **Home:** "Shravya" in Manrope 28/800 and "श्रव्य" beside it in Noto Sans
  Devanagari, then a placeholder card "Turn a document into audio" / "Coming
  soon", styled like the mockup's card but with no buttons.
- **Library, Voices:** the screen title and a `PlaceholderCard` with one
  line.
- **Settings:** the title; the "Appearance" section label; the theme picker;
  the hint line; at the bottom "Version 0.1.0 (1)".
- Every screen is a `CustomScrollView` with the tab's controller, inside a
  `SafeArea`, with 24 side padding as in the mockups. It scrolls when text is
  large or the phone is small.

### 4.6 Accessibility (spec 4.5)

- `NavigationBar` gives each tab its label and "selected" state; the SVG
  icons are excluded from semantics (the label speaks for them).
- Theme picker: each option is a `Semantics(inMutuallyExclusiveGroup: true,
  checked: ..., button: true, label: "Light")` inside a group labelled
  "Theme". The small pictures are excluded. Each option is at least 120 high.
- Text size: no fixed heights around text; the bar labels use
  `maxLines: 1` with scale-down so the 4 tabs still fit at 200%.
- Contrast: a unit test computes the WCAG ratio for every text-on-background
  pair the screens use (text, secondary text and accent text on background,
  card and bar; selected and unselected bar items on the bar), in both themes.
  AA: 4.5 for text, 3 for icons and large text. If a token fails, the plan
  is to darken (or lighten) it slightly and tell you before changing the
  design value.

### 4.7 Platform setup (spec 4.1, Q4, Q6)

- `flutter create --org app --project-name shravya --platforms android,ios`,
  then: Android `applicationId` and `namespace` `app.shravya`, `minSdk 26`;
  iOS bundle id `app.shravya`, deployment target 15.0. Display name
  "Shravya" on both.
- Portrait only: `android:screenOrientation="portrait"` on the activity, and
  only portrait in iOS `Info.plist` (iPhone). iPad keeps all orientations, as
  Apple requires; the phone layout is used there.
- Release builds use the debug signing key for now (as the bench app).
- Placeholder app icon: Flutter's default for now (spec: out of scope).

## 5. Test and check plan, mapped to the acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | Builds and runs on Android and iOS | `flutter build apk --release` locally and in CI; installed and run on the Nord. iOS: the `app-ios` CI job, run once by hand after 2027-01-01 (Q4). |
| 2 | 4 tabs, placeholders | Widget tests: 4 labelled tabs in order; tapping each shows its screen; scroll place kept; tap-again-to-top; back goes Home, then leaves. |
| 3 | Theme choice, System live, saved, no flash | Widget tests: each option changes `Theme.of` brightness; with System, changing the test's platform brightness flips the app; the value is saved; a stored `dark` gives a dark first frame; a broken stored value gives System. By hand on the Nord: Android quick-settings dark toggle while the app is open. |
| 4 | Tokens match the design | Unit test: every token equals the spec table. Golden images of Home and Settings in Light and Dark, compared by eye with the mockups once, then kept as the reference (Q7). |
| 5 | Labels, 48 × 48, 200% text, AA contrast | `meetsGuideline(androidTapTargetGuideline)`, `iOSTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline` on every screen in both themes; the contrast unit test; every screen at text scale 2.0 on a 360 × 640 surface with no overflow error. TalkBack by hand on the Nord. |
| 6 | Text from one file | All screen text uses `AppLocalizations`; the literal-check test (4.1) also fails on a quoted English sentence in a screen file. |
| 7 | Section 6 checks | All the above, plus cold start on the Nord: `adb shell am start -W`, release build, median of 5, ≤ 2 s. |

Golden tests carry the tag `golden`. They run only on Linux CI; locally they
are skipped (`dart_test.yaml`). The first images are made by CI with
`--update-goldens`, downloaded, checked by eye, and committed.

## 6. CI

A new workflow `app.yml`, cheap and Linux only by default:

- **On push** to `app/**` or `app.yml`: `ubuntu-latest`, Flutter 3.50.1:
  `flutter analyze`, `flutter test` (goldens included), and
  `flutter build apk --release`. About 8 to 10 minutes.
- **`app-ios`** job: `macos-latest`, `flutter build ios --simulator
  --no-codesign`. Runs **only when started by hand** (`workflow_dispatch`
  with an input), so no push spends macOS minutes. Run once after
  2027-01-01 to close criterion 1. Later, once minutes allow, it can move to
  pushes on `app/**`.
- A dispatch input `update-goldens` runs the tests with `--update-goldens`
  and uploads the images as an artifact.

The `extract` run is not started by any of this (it watches `packages/` and
`corpus/` only).

Pushing is asked first for ST-08. Pushes are batched: the app work is
committed in small commits and pushed in as few batches as possible, with
`[skip ci]` on all but the last of a batch.

## 7. Dependencies

New in `app/` only: `flutter_riverpod`, `go_router`, `shared_preferences`,
`flutter_svg`, `package_info_plus`, `intl`; dev: `flutter_lints`. No change
to any package under `packages/`.

## 8. Risks

| Risk | What we do |
|---|---|
| A design colour fails AA contrast (for example secondary text on the dark bar) | The contrast test shows it; I propose the smallest change and ask you before changing the design value. |
| Golden images differ between machines | Goldens run on Linux CI only, with the real fonts loaded. |
| The `material_ui` package and Flutter 3.50 differ from older guides | Follow the bench app, which already builds with them. |
| CI minutes are low until 2027-01-01 | Linux only, batched pushes, iOS by hand after the reset. About 2 to 3 pushes in this story (about 30 Linux minutes). |
| Large text breaks the bar | Labels scale down to fit; tested at 200% on 360 wide. |
| Font downloads | Only from the official Google Fonts GitHub repository; asked first; licences kept. |

## 9. Out of this plan

- Onboarding, Home content, Library, Voices, Player (later stories).
- Other Settings rows, sign-in, Hindi.
- App icon and splash, release signing, store setup.
