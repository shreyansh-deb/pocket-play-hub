# Pocket Play Hub — Design Bible

This document captures the non-negotiable visual craft standards for **Pocket Play Hub** (Godot 4.8, Android `arm64-v8a`). Every screen, modal, card, and future game cartridge must obey these laws.

## The 5 Anti-Slop Laws

1. **Borderless Tonal Bento Surfaces (Zero Wireframe Boxes)**
   - Never wrap cards, rows, or sections in generic `1px` grey outlines.
   - Establish hierarchy strictly through tonal surface stepping (`#090B12` canvas → `#14141C` primary tonal card → `#1E1E28` nested pill → `#16161F` elevated sheet) and soft grounded elevation shadows.
   - Reserve crisp `1px` vertical top-rim specular highlights (`White 16%` top → `White 3%` bottom) exclusively for floating glass pills and hero focal surfaces.

2. **Geometric Sans-Serif Typography & Tabular Numerals**
   - Never use Godot's default fallback font or monospace numerals anywhere in UI.
   - Use bundled `Plus Jakarta Sans` weights (`Regular`, `Medium`, `SemiBold`, `Bold` in `res://hub/assets/fonts/`) wrapped in `FontVariation` with `opentype_features = { "tnum": 1 }` so card counts, scores, and timers never jitter.
   - Write warm, concise sentence-case labels (`Play solo`, `Call bluff`, `Declare rank`, `Fill empty slots with bots`). Avoid robotic ALL-CAPS labels and cramped zero-padding boxes.

3. **Uniform Rounded SVG Iconography**
   - Never draw primary UI glyphs with ad-hoc GDScript arcs or platform emojis.
   - Use uniform `24×24` rounded `.svg` icons (`stroke-width="2"`, round caps and joins) in `res://hub/assets/icons/`, imported at `svg/scale = 3.0` and tinted via `UiIcon`.

4. **Native Mobile Controls & Balanced Geometry**
   - Zero visible desktop scrollbars (`SCROLL_MODE_SHOW_NEVER` on touch rails/sheets).
   - Never use flat button grids for boolean preferences — use grouped rounded tonal cards with clean `1px` hairline dividers and animated Material 3 Expressive pill toggle switches (`48×28`, `22×22` thumb with `check`/`close` icon).
   - Never ship orphan grid holes (`[K] [ ] [ ] [ ]`) — use symmetrical balanced layouts (e.g., `5 / 5 / 3` centered for the 13 playing-card ranks).
   - All bottom sheets and modals must be **100% solid opaque (`alpha = 1.0`)** with `24–28px` rounded corners, `20px` internal padding, and a frosted blurred backdrop scrim (`BackBufferCopy` + 2-pass blur `0 → 10px` + `58%` dim, respecting `Motion.reduced_motion`).

5. **Tactile Game Feel & Safe-Area Hygiene**
   - Respect Android safe-area insets on every screen; anchor floating toasts strictly below `safe_top + 10px`.
   - Give cards physical cardstock cues (`card_surface.gdshader` woven linen grain + diagonal sheen, `card_crest.svg` bespoke card back, strict `z_index = 0` sibling order, `scale = Vector2.ONE`, `-14px` vertical selection lift with cyan `#17C8E8` rim).
   - Tune procedural SFX to warm phone-speaker resonance (`360–920 Hz`, raised-cosine attack, cascaded RC low-pass filtering).
   - Keep `fps_overlay_enabled = false` by default and global Android Back auto-quit disabled.

## OLED Obsidian Core Tokens
| Token | Value | Usage |
| --- | --- | --- |
| `bg_primary` | `#090B12` | Edge-to-edge canvas |
| `bg_surface` | `#14141C` | Primary tonal Bento card |
| `bg_sheet` | `#16161F` | Solid opaque bottom sheets & modals |
| `bg_elevated` | `#1E1E28` | Nested pills, inputs, secondary controls |
| `bg_hover` | `#272734` | Hover / active press tonal step |
| `accent` | `#747BFF` | Primary actions, active turn rings, toggles |
| `cyan` | `#17C8E8` | Card selection rim, secondary interactive tint |
| `crimson` | `#FF3867` | Bluff catch, danger, red suits |
| `success` | `#37D99A` | Truthful play, confirmations, positive states |
| `text_primary` | `#E8ECF5` | Primary ink |
| `text_secondary` | `#9CA4B8` | Supporting labels |
| `text_muted` | `#69738A` | Quiet meta captions |

## Opponent Personality Palettes
- **Nova:** Violet (`#8B7CFF`)
- **Raze:** Crimson-Amber (`#FF6B57`)
- **Koi:** Cyan-Teal (`#17C8E8`)
