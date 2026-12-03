# Fonts

From the official Google Fonts repository, commit
`a3ce071dcb9e6fee84b92523b8064a9eee8742ad` (2026-12-03), files renamed:

| File | Source in google/fonts |
|---|---|
| `Manrope-Variable.ttf` | `ofl/manrope/Manrope[wght].ttf` |
| `Inter-Variable.ttf` | `ofl/inter/Inter[opsz,wght].ttf` |
| `NotoSansDevanagari-Variable.ttf` | `ofl/notosansdevanagari/NotoSansDevanagari[wdth,wght].ttf` |

All three are under the SIL Open Font License 1.1 (`OFL-*.txt`). The app
shows these licences in its licence page.

They are variable fonts: one file holds every weight. Each text style sets
the weight on the font's `wght` axis (`lib/src/theme/app_theme.dart`).
