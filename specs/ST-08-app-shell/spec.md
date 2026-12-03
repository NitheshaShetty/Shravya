# ST-08 · App shell, navigation and theme: Spec

| | |
|---|---|
| **Story** | [ST-08](../../docs/story.md#st-08--app-shell-navigation-and-theme) |
| **PRD** | 9.1 (Onboarding), 9.2 (Home), 9.10 (Settings), 11 (Compatibility, Accessibility) |
| **Design** | [design/README.md](../../design/README.md): Home (`Main`, `HomeDark`), Settings (`Settings`) |
| **Depends on** | Nothing. The first app-UI story. |
| **Used by** | Every later app story: ST-09 (import, on Home), ST-12 (Voices tab), ST-14 (player), ST-18 (Library tab), and the Settings rows that come with their stories |
| **Status** | Android done, 2026-12-03; iOS build waits for 2027-01-01. See [verification](verification.md) |
| **Next** | plan.md, after approval |

## 1. Why

So far Shravya is a set of Dart packages and a test app (`tools/extract_bench`).
There is no real app yet. Every screen in the later stories needs a home:
a Flutter project, a way to move between tabs, and one shared look.

If each story added its own colours and fonts, the app would drift away from
the design and the two themes would not match. So this story builds the frame
once:

- the `app/` Flutter project, for Android and iOS;
- a bottom bar with 4 tabs: Home, Library, Voices, Settings;
- the colours, fonts and corner sizes from the design, in Light and Dark;
- a theme choice (Light, Dark, System) in Settings, which is remembered;
- screen-reader labels and large touch targets from the start.

## 2. Scope

**In scope**
1. **The app project** in `app/` (4.1).
2. **The bottom bar** with 4 tabs and simple placeholder screens (4.2).
3. **Design tokens**: colours, fonts, text sizes, corner sizes and spacing,
   for Light and Dark (4.3).
4. **The theme choice** in Settings: Light, Dark or System. System follows the
   phone, live. The choice is saved (4.4).
5. **Accessibility basics**: labels, touch targets, large text, contrast (4.5).
6. **App text in one place**, English only, ready for other languages (4.6, Q5).

**Out of scope**

| Item | Where |
|---|---|
| Choosing a file, "Paste text", the "Convert a document" card working | ST-09 |
| "Continue listening" and "Recently played" on Home | ST-17, ST-18 |
| The Library list, search, sort | ST-18 |
| The voice list and preview | ST-12 |
| The player screen (dark in both themes) | ST-14 |
| Settings rows other than Appearance (default voice, speed, language, notifications, account, storage, privacy) | With the story that adds each feature (Q3) |
| Onboarding screens (PRD 9.1) | Later, in the backlog (Q1) |
| Sign-in, account | ST-22 |
| Hindi and other app languages | Later (Q5) |
| Tablet layouts | Later. Phones only now; on a tablet the phone layout must still work. |
| App icon and splash artwork | Later. A plain placeholder icon now. |

## 3. Terms

| Term | Meaning |
|---|---|
| **Shell** | The frame around every screen: the bottom bar and the tab screens. |
| **Tab** | One of the 4 places in the bottom bar. |
| **Placeholder screen** | A simple screen for a tab whose story isn't built yet: a title and one line saying what will be there. |
| **Design token** | One named design value, such as "card colour" or "large corner size", used everywhere instead of typing the value. |
| **Theme choice** | What the user picked: Light, Dark or System. |
| **System** | Follow the phone's own light or dark setting. |

## 4. Requirements

### 4.1 The app project

- A Flutter project in `app/`, named Shravya on the phone's home screen.
- App id `app.shravya` (Q6).
- Runs on Android and iOS phones: Android 8 (API 26) and up, iOS 15 and up (Q4).
- Uses the same Flutter and Dart versions as `tools/extract_bench`.
- It does not use the extraction packages yet (ST-09 adds them). This keeps
  this story quick to build and test.
- Portrait only for now.

### 4.2 Navigation

- A bottom bar with 4 tabs, in this order: **Home**, **Library**, **Voices**,
  **Settings**. Each has an icon and a text label, as in the design.
- The app opens on Home.
- The selected tab is shown in the accent colour; the others in the
  secondary text colour (as in the design).
- Each tab keeps its own place. Moving to another tab and back does not reset
  its scroll position.
- Tapping the tab that is already open scrolls its screen back to the top.
- Android back button: on a tab other than Home, it goes to Home. On Home,
  it leaves the app.
- **Home** shows the app name "Shravya" with "श्रव्य" in Devanagari, and a
  placeholder card "Turn a document into audio", with the line "Coming soon".
  Nothing on it can be tapped except the bottom bar.
- **Library** and **Voices** show a placeholder: the title and one line, for
  example "Your converted documents will appear here."
- **Settings** shows the title and the Appearance section (4.4), and the app
  version at the bottom.

### 4.3 Design tokens

All colours, fonts, text sizes, corner sizes and spacing come from one set of
tokens, with a Light and a Dark version. No screen types a colour or size of
its own.

Colours (from `design/README.md` and the Settings mockup):

| Token | Light | Dark |
|---|---|---|
| Background | `#F7F5F0` | `#121120` |
| Card | `#FFFFFF` | `#1F1D33` |
| Bottom bar | `#FFFFFF` | `#1A1930` |
| Text | `#1B1A2E` | `#F2F1FA` |
| Secondary text | `#5C5B6E` | `#A9A7C2` |
| Border | `#E7E4DC` | `#2E2C4A` |
| Chip (soft accent fill) | `#E6E3F7` | `#2E2C4A` |
| Accent | `#3D3BB8` | `#3D3BB8` |
| Accent as text or icon | `#3D3BB8` | `#A9A8FF` |
| Selected outline | `#3D3BB8` | `#8B89F0` |
| Highlight (saffron) | `#E8A33D` | `#E8A33D` |

Fonts:
- **Manrope** for headings (screen titles 28, weight 800).
- **Inter** for body text, buttons and labels.
- **Noto Sans Devanagari** for "श्रव्य" and any Hindi text.
- The fonts are part of the app, so they work offline on first launch (Q2).

Corner sizes, as in the mockups: small 12, medium 18 (cards, the theme
options), large 24, and fully round for avatars and pills. Section labels:
13, weight 600, capitals, in the secondary text colour.

### 4.4 Theme choice

- Settings has an **Appearance** section with 3 options side by side:
  **Light**, **Dark**, **System**, each with a small picture of the look, as
  in the Settings mockup. Exactly one is selected.
- The first time the app opens, the choice is **System**.
- Choosing an option changes the whole app at once, without a restart.
- **System** follows the phone. If the phone switches between light and dark
  while the app is open (by hand or on a schedule), the app follows within a
  second, without a restart.
- Below the options, one line explains the current state:
  - System: "Follows your phone setting. Currently light." (or "dark")
  - Light: "Light theme on."
  - Dark: "Dark theme on. Easier on the eyes at night."
- The choice is saved on the phone. It is still in place after closing the
  app, a phone restart, and an app update.
- The app never flashes the wrong theme on start: the first frame already
  uses the saved choice.
- The phone's status bar and Android navigation bar icons are readable in both
  themes (dark icons on light, light icons on dark).

### 4.5 Accessibility

- Every tab, button and icon that does something has a screen-reader label.
  Icons that only decorate are hidden from the screen reader.
- The screen reader announces the selected tab ("Home, tab, 1 of 4,
  selected"), and the theme options as a group of choices ("Dark, selected").
- Every touch target is at least **48 × 48**. The story says 44; 48 meets both
  the Android and the iOS guidance.
- Text grows with the phone's text size setting, up to 200%, without text
  being cut off or overlapping on any screen in this story. The bottom bar
  labels may wrap or shrink a little but stay readable.
- Text and background colours meet WCAG AA contrast: 4.5 to 1 for normal
  text, 3 to 1 for large text and icons, in both themes.
- Checked by hand with TalkBack on the Nord, and with VoiceOver when an
  iPhone is available.

### 4.6 App text

- All text the user sees is kept in one place, in English, with a key for
  each string (Q5). This fits the message keys from ST-07.
- Screens never type their own text.

## 5. Edge cases

| Case | Expected |
|---|---|
| The phone switches to dark at sunset while the app is open, choice is System | The app turns dark within a second. |
| Same, choice is Light | The app stays light. |
| The saved choice can't be read (storage damaged or empty) | Fall back to System, no crash. |
| Text size at 200% | All screens readable; nothing cut off; can scroll where needed. |
| A small phone (360 × 640) | Everything fits; screens scroll where needed. |
| A tablet | The phone layout, stretched to the width; usable, not polished. |
| The phone is in a language other than English | The app shows English. |
| Bold text or "reduce motion" turned on in the phone | Bold text is respected; the theme change has no animation that ignores reduce motion. |
| First launch with no network | Fonts and everything else work (fonts are in the app). |

## 6. Checks and thresholds

| Measure | Threshold |
|---|---|
| Widget tests: 4 tabs, labels, selection, tab switching, back button | All pass |
| Widget tests: theme choice changes the look; System follows a simulated phone change; saved choice is read on start | All pass |
| Contrast of every text and icon colour pair in the tokens | AA in both themes (a test computes it) |
| Touch targets on every screen in this story | ≥ 48 × 48 (Flutter's accessibility guideline test) |
| Text at 200% | No overflow errors in widget tests |
| Screens vs design | Home placeholder and Settings match the mockups in both themes, checked by eye from screenshots (golden images, Q7) |
| Release build | Android APK builds; runs on the Nord. iOS: see Q4 |
| Cold start to first frame, release build, on the Nord | ≤ 2 s |

## 7. Errors

This story shows no error messages. The only failure, a saved theme that can't
be read, falls back to System quietly (5).

## 8. Acceptance criteria

1. A Flutter project in `app/` builds and runs on Android and iOS (4.1, Q4).
2. A bottom bar has 4 tabs (Home, Library, Voices, Settings), with
   placeholder screens where a story isn't built yet (4.2).
3. The theme can be set to Light, Dark or System. System follows the phone
   setting live. The choice is saved and used from the first frame (4.4).
4. The design tokens (colours, fonts, corner sizes) match `design/README.md`
   and the mockups in both themes (4.3).
5. Screen-reader labels are set on navigation and icons; touch targets are at
   least 48 × 48; text scales to 200%; contrast meets AA (4.5).
6. All user-visible text comes from one English string file with keys (4.6).
7. The checks in section 6 pass.

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Onboarding (PRD 9.1, 4 intro screens with Skip): in this story, or later? | **Decided 2026-12-03:** later. It isn't in the ST-08 criteria, and the screens would describe features that don't exist yet. Add it to the backlog. |
| Q2 | Fonts: put them inside the app, or download them on first use? | **Decided 2026-12-03:** inside the app. Works offline and sends nothing to a server; adds about 1 MB. |
| Q3 | Settings in this story: Appearance only, or also the other rows from the mockup (default voice, speed, language, notifications) shown as "Coming soon"? | **Decided 2026-12-03:** Appearance and app version only. Each row comes with the story that makes it work, so nothing on screen does nothing. |
| Q4 | iOS: the story asks that the app builds and runs on iOS. There is no Mac, and a CI iOS build uses macOS minutes (counted 10×; about 180 left this month). How do we check it? | **Decided 2026-12-03:** build Android now. Add a small iOS build job that runs only when `app/` changes, but run it once, after the minutes reset on 2027-01-01. The story is Done when it passes. Lowest versions: Android 8 (API 26), iOS 15. |
| Q5 | App languages: set up the translation system now (English only), or just keep English text in one Dart file? | **Decided 2026-12-03:** set it up now with Flutter's standard translation files, English only. Adding Hindi later is then only a new file. |
| Q6 | App id (the permanent name in the stores, hard to change later): `app.shravya`, or something else? | **Decided 2026-12-03:** `app.shravya`. It matches the bench app (`app.shravya.extract_bench`). |
| Q7 | Screenshot ("golden") tests of the screens in both themes: add them? | **Decided 2026-12-03:** yes, for Home and Settings in Light and Dark. They catch look changes in later stories. They run on Linux CI only, as they differ slightly between systems. |
