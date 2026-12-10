# DESIGN.md — Genesis (iOS Manga Reader, v2.0 Modern Liquid Glass & Bento)

> The shared source of interface values. Read this whole file before UI work.
> Use values by role/token name. Add a missing role here and in code tokens together.
> Do not introduce undocumented interface values.

Updated: 2026-12-08

## Direction

- **Concept:** Late-night iOS 26 media lounge — deep zero-nit canvases, plush borderless squircle surfaces (`24px` radius), asymmetric bento telemetry, and floating translucent Liquid Glass chrome where vibrant manga artwork refracts beneath the navigation capsule.
- **Qualities:** Plush, cover-forward, iOS-native tactile depth.
- **Avoid:** Flat boxy admin wireframes (`1px` hard borders on every card), legacy edge-to-edge bottom tab bars, uniform identical stat grids (`slop:identical-card-grid`), tracked-caps eyebrows (`slop:tracked-caps-label`).
- **Motion:** Immediate 3-layer press (`~4px` perimeter compression in `80ms` + touch-point bloom + damped spring release), sliding glass capsule indicators (`--ui-spring-snap`), smooth sheet transitions, and reduced-motion crossfades.
- **Signature details:**
  1. **Icon-Only Floating iOS 26 Liquid Glass Pill Tab Bar + Sticky "Now Reading" Mini-Bar:** Content scrolls edge-to-edge *underneath* a frosted 5-icon capsule (`backdrop-filter: blur(28px) saturate(195%)`), paired with a sticky Spotify-style "Now Reading" mini-bar above it on Library, Search, History, and Settings so readers can resume in one tap from anywhere.
  2. **Full-Bleed Poster Home Hero + Compact Drop Rows:** Edge-to-edge artwork flows behind the transparent status bar into a floating glass resume card and compact new-chapter rows, followed by asymmetric Bento telemetry (`Time read` sparklines, full-bleed cover-fade `Most read`, Monthly Recap mosaic, and daily History timeline).
  3. **5 Multi-Surface Themes + Cover Backdrop Glow:** *OLED Crimson* (default `#000000` + `#D93648`), *Midnight Slate* (`#0B0C10` + `#5865F2`), *Abyssal Tide* (`#061012` + `#2DD4BF`), *Daylight Glass* (`#F2F2F7` + `#C92639`), and *Warm Newsprint* (`#EFE8D8` + `#2B4C7E`).

## Code tokens

| Platform | File | Naming |
| --- | --- | --- |
| Web UI Showcase | `design-showcase/styles/tokens.css` | `--color-canvas`, `--glass-bg`, `--radius-bento` |
| iOS 18+ / 26 | `GenesisUI/Tokens/DesignTokens.swift` | `GenesisColor.canvas`, `GenesisRadius.bento` |

Units: `1 pt` (iOS) = `1 CSS px` (`393×852 pt` iPhone 16 Pro baseline).

## Fonts

| Role | Family | Fallback | Weights | Loading | Notes |
| --- | --- | --- | --- | --- | --- |
| UI / text | SF Pro / `-apple-system` | `BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif` | 400, 500, 600, 700 | System | Native Dynamic Type & automatic CJK fallback |
| Mono / numerals | SF Mono / `ui-monospace` | `"Cascadia Mono", Consolas, monospace` | 500, 600 | System | `tabular-nums` for chapter progress, hours, conflict counts |

## Type scale

| Role | Token | Size | Line height | Weight | Tracking | Usage |
| --- | --- | --- | --- | --- | --- | --- |
| hero-title | `type-hero` | `30px` | `1.12` | `700` | `-0.025em` | Top screen greeting / screen header (`Late night read?`, `Library`, `Stats`) |
| stat-num | `type-stat` | `28px` | `1.08` | `700` | `-0.025em` | Bento big numbers (`142h 30m`, `28.4k`, `14`) |
| h2 | `type-h2` | `19px` | `1.22` | `700` | `-0.015em` | Section headers (`Continue Reading`, `Haven't Read in a While`) |
| card-title | `type-card-title` | `17px` | `1.24` | `600` | `-0.01em` | Featured chapter title & rich library card series title |
| body | `type-body` | `14px` | `1.42` | `400` | `0` | Author names, chapter progress lines, synopses |
| label | `type-label` | `13px` | `1.22` | `600` | `0` | Pill buttons, category capsules, cover shelf titles |
| caption | `type-caption` | `11.5px` | `1.3` | `500` | `0` | Heatmap axis labels, floating tab labels, subtle metadata |

## Color

| Role | Token | OLED Crimson | Midnight Slate | Abyssal Tide | Daylight Glass | Warm Newsprint |
| --- | --- | --- | --- | --- | --- | --- |
| canvas | `color-canvas` | `#000000` | `#0B0C10` | `#061012` | `#F2F2F7` | `#EFE8D8` |
| surface | `color-surface` | `#131316` | `#15171E` | `#101D20` | `#FFFFFF` | `#FAF5E8` |
| surface-2 | `color-surface-2` | `#1E1E24` | `#202430` | `#182B30` | `#E6E6EE` | `#EAE1CD` |
| surface-3 | `color-surface-3` | `#282830` | `#2B3040` | `#213940` | `#DADAE5` | `#DDD2BA` |
| text | `color-text` | `#F5F5F7` | `#F3F4F8` | `#ECF5F4` | `#141417` | `#231F1A` |
| text-muted | `color-text-muted` | `#A1A1AA` | `#9FA6B8` | `#98B0AE` | `#575761` | `#595044` |
| text-subtle | `color-text-subtle` | `#8A8A93` | `#868EA3` | `#7F9997` | `#6C6C78` | `#6C6254` |
| action | `color-action` | `#D93648` | `#5865F2` | `#2DD4BF` | `#C92639` | `#2B4C7E` |
| on-action | `color-on-action` | `#FFFFFF` | `#FFFFFF` | `#04221E` | `#FFFFFF` | `#FCF9F2` |
| action-text | `color-action-text` | `#FF6473` | `#8B95FF` | `#4EEADF` | `#BE2234` | `#2B4C7E` |
| action-soft | `color-action-soft` | `rgba(217,54,72,0.18)` | `rgba(88,101,242,0.2)` | `rgba(45,212,191,0.18)` | `rgba(201,38,57,0.12)` | `rgba(43,76,126,0.14)` |
| glass-bg | `glass-bg` | `rgba(28,28,34,0.68)` | `rgba(26,29,40,0.72)` | `rgba(18,34,38,0.72)` | `rgba(255,255,255,0.76)` | `rgba(250,245,232,0.8)` |
| glass-rim | `glass-rim` | `rgba(255,255,255,0.16)` | `rgba(255,255,255,0.15)` | `rgba(255,255,255,0.15)` | `rgba(20,20,23,0.1)` | `rgba(35,31,26,0.12)` |
| card-rim | `card-rim` | `rgba(255,255,255,0.05)` | `rgba(255,255,255,0.06)` | `rgba(255,255,255,0.06)` | `rgba(20,20,23,0.06)` | `rgba(35,31,26,0.08)` |

Measured contrast pairs (all ≥ 4.5:1):
- `text / canvas`: `19.29:1` (Crimson), `17.79:1` (Midnight), `17.36:1` (Tide), `16.48:1` (Daylight), `13.42:1` (Newsprint).
- `text-muted / surface`: `7.24:1` (Crimson), `7.35:1` (Midnight), `7.51:1` (Tide), `7.14:1` (Daylight), `7.26:1` (Newsprint).
- `text-subtle / surface`: `5.42:1` (Crimson), `5.47:1` (Midnight), `5.67:1` (Tide), `5.18:1` (Daylight), `5.49:1` (Newsprint).
- `on-action / action`: `4.59:1` (Crimson), `4.61:1` (Midnight), `9.01:1` (Tide), `5.50:1` (Daylight), `8.19:1` (Newsprint).

## Spacing & Radii

- Spacing scale: `4, 8, 12, 16, 20, 24, 32, 48` (`--space-1` .. `--space-12`).
- Bottom scroll clearance: `96px` so content scrolls cleanly behind and past the floating Liquid Glass tab capsule.
- Radii:
  - `radius-cell: 3.5px` (heatmap contribution squares)
  - `radius-cover: 12px` (`2:3` manga covers)
  - `radius-button: 14px` (primary `"Continue"` CTA inside hero cards)
  - `radius-bento: 24px` (hero cards, rich library cards, stats bento tiles, conflict cards)
  - `radius-sheet: 28px` (top floating glass library header & bottom modal sheets)
  - `radius-pill: 9999px` (Liquid Glass tab bar, circular `40×40` icon buttons, category track)

## Components

- **Liquid Glass Tab Capsule:** `height: 64px`, `margin: 0 16px 12px`, `border-radius: 9999px`, `backdrop-filter: blur(28px) saturate(185%)`, `box-shadow: inset 0 1px 0 var(--glass-rim), 0 14px 36px rgba(0,0,0,0.45)`. Active tab receives a soft pill plate (`border-radius: 9999px`) and `color-action-text`.
- **Circular Glass Action Buttons:** `40×40px` (`38×38px` inside rich library cards), `border-radius: 9999px`, subtle specular rim. Quick-resume button uses `color-action-soft` fill with `color-action-text` play icon.
- **18+ Blur Treatment (`NSFW-01/02`):** Frosted glass cover blur (`blur(18px) saturate(0.8)`), subtle halftone texture + compact frosted `18+` pill, and blurred title text (`filter: blur(5.5px)`) until tapped to peek.
