# Design

UI mockups for the Shravya MVP. The live, clickable canvas is a private Claude artifact:
https://claude.ai/artifact/MZAtmzzYdQyFEug9QFmGkd

`mockups/` holds the canvas source (one `.dc.html` file per screen, plus `canvas.json` for the layout). Use these files as a visual reference for the Flutter app. They are not meant to be opened directly in a browser.

## Screens

| File | Screen | Theme |
|---|---|---|
| `Main.dc.html` | Home | Light |
| `Preview.dc.html` | Document preview, Start from section or page (PRD 8.7.1) | Light |
| `Player.dc.html` | Player with Text / Wave switch | Dark in both themes |
| `Library.dc.html` | Library | Light |
| `Settings.dc.html` | Settings with Light / Dark / System theme picker | Both |
| `HomeDark.dc.html`, `PreviewDark.dc.html`, `LibraryDark.dc.html` | Dark versions | Dark |

## Visual direction

| Token | Light | Dark |
|---|---|---|
| Background | `#F7F5F0` | `#121120` |
| Card | `#FFFFFF` | `#1F1D33` |
| Text | `#1B1A2E` | `#F2F1FA` |
| Secondary text | `#5C5B6E` | `#A9A7C2` |
| Border | `#E7E4DC` | `#2E2C4A` |
| Accent | `#3D3BB8` (text on dark: `#A9A8FF`) | same |
| Highlight | `#E8A33D` (saffron) | same |

Fonts: Manrope (headings), Inter (body), Noto Sans Devanagari (श्रव्य).
