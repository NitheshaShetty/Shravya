# Shravya app

The Flutter app for Android and iOS. ST-08 built the frame: 4 tabs (Home,
Library, Voices, Settings), the design tokens, and the Light / Dark / System
theme choice. Later stories fill in the tabs.

Spec, plan and tasks: [specs/ST-08-app-shell](../specs/ST-08-app-shell/spec.md).

## Run and test

```
flutter pub get
flutter run                  # on a connected phone
flutter test                 # all tests; goldens are skipped off Linux
flutter build apk --release
```

The golden screenshots (`test/goldens/`) are made on Linux only. To make new
ones, start the `app` workflow by hand with **update-goldens**, download the
`goldens` artifact, check the images, and commit them.

## Where things are

| Path | What |
|---|---|
| `lib/src/theme/tokens.dart` | Every colour, font, size and corner. Change the look here only. |
| `lib/src/theme/app_theme.dart` | Light and Dark `ThemeData` built from the tokens; text style helpers. |
| `lib/src/theme/theme_choice.dart` | The theme choice, saved with `shared_preferences`. |
| `lib/src/router.dart`, `lib/src/shell/` | Tabs (go_router), bottom bar, back button. |
| `lib/l10n/app_en.arb` | All text the user sees. Run `flutter gen-l10n` after changing it. |
| `assets/fonts/` | Manrope, Inter, Noto Sans Devanagari (variable fonts, OFL). |
| `assets/icons/` | Bottom bar icons, from the mockups. |

## Rules

- Screens never type a colour, font name or English sentence: a test
  (`no_literals_test.dart`) fails if they do. Use the tokens and the string file.
- Text styles use `shravyaStyle()` or `withWeight()`. The fonts are variable
  fonts, so the weight must also be set on the `wght` axis.
- State is held with Riverpod. Navigation uses go_router.

## Notes

- Android: `kotlin.incremental=false` in `android/gradle.properties`, because on
  the dev PC the project and the pub cache are on different drives.
- iOS is built only in CI (`app` workflow, **ios** input, by hand).
