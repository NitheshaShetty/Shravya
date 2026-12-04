# ST-08: verification against spec section 8 (task I2)

**2026-12-03.** Tests ran on the PC (78 pass, 4 goldens skipped) and in CI:
the goldens run [47137349812](https://github.com/NitheshaShetty/Shravya/actions/runs/47137349812)
and the push run [47139267527](https://github.com/NitheshaShetty/Shravya/actions/runs/47139267527)
(commit `353e007`, Linux: analyze, all tests with goldens, release APK).
Hand checks on the OnePlus Nord (Android 12) with the release APK.

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | A Flutter project in `app/` builds and runs on Android and iOS | Android: release APK builds on the PC and in CI; runs on the Nord. iOS: the simulator build passed in run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694), 2026-12-04 (commit `f76468e`) | **PASS** |
| 2 | A bottom bar has 4 tabs, with placeholder screens | `app_test.dart`: 4 labelled tabs in order, starts on Home, each tab shows its screen, scroll place kept, tapping the open tab goes to the top, back goes Home then leaves. On the Nord: tabs and back button as expected | PASS |
| 3 | Light, Dark or System; System follows the phone live; saved; used from the first frame | Tests: stored Dark gives a dark first frame; System follows a phone change; Light ignores it; choosing in Settings applies and saves; a broken stored value gives System. On the Nord: the app followed the phone's dark-mode switch while open; Dark kept after closing the app and after a phone restart (checked by you); status bar icons right from the first frame (fixed during H3) | PASS |
| 4 | Tokens match `design/README.md` and the mockups in both themes | `theme_test.dart`: every colour equals the spec table; radii; fonts. Golden images of Home and Settings in both themes checked by eye against the mockups and committed | PASS |
| 5 | Screen-reader labels; touch targets ≥ 48 × 48; text to 200%; AA contrast | `accessibility_test.dart`: Android and iOS tap target, labelled tap target and text contrast guidelines on all 4 screens in both themes; every screen at 200% on 360 × 640 with no overflow. Contrast test: 22 colour pairs pass AA. On the Nord (by you): TalkBack reads tabs and theme options; largest text fine | PASS |
| 6 | All text from one English string file with keys | `lib/l10n/app_en.arb` with `flutter gen-l10n`; `no_literals_test.dart` finds no sentences, colours or font names in screens | PASS |
| 7 | The checks in spec section 6 pass | All of the above. Cold start on the Nord, release build: median 411 ms (limit 2 s) | PASS |

**Result:** every criterion is met on Android. The story is Done once the iOS
build passes (task H4, after 2027-01-01).

**2026-12-04:** the iOS build passed (run [47379094694](https://github.com/NitheshaShetty/Shravya/actions/runs/47379094694)), after the repo went
public. Every criterion is met. **ST-08 is Done.**

## Found and fixed during the checks

- The version line's thin digits failed Flutter's pixel-based contrast check
  at weight 400 (the colour itself is 6:1); it is now weight 500.
- The bars in the small theme pictures had round ends; they now use the
  mockup's corners.
- After a restart with Dark saved and the phone light, the status bar icons
  were dark for a moment; `main()` now sets them from the saved choice.
- The Android launch window now uses the app's background colours.
- Release builds on this PC needed `kotlin.incremental=false` (project and
  pub cache on different drives).

## Changes to the plan

- Fonts are variable fonts, one file per family (B1, approved): the official
  repository no longer has separate files per weight.
