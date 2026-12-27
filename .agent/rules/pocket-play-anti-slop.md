# Pocket Play Universal Anti-AI-Slop Engineering & Visual Rules

These permanent workspace rules apply to **every** game cartridge, Hub screen, modal, widget, shader, and Bot AI inside `pocket-play-hub`.

## 1. No Generic AI-Slop UI
- **Never** use generic SaaS dashboard layouts, excessive neon glow/bloom spam, harsh 1px neon borders on cards, or arbitrary clashing color combinations.
- Build visual hierarchy through restrained grounded shadows, clean geometry, subtle tonal surface stepping, tactile depth, and intentional negative space.
- Reserve accent colors strictly for primary CTAs, active selections, and turn indicators—never as full-panel background fills.

## 2. Physical Cardstock Craft
- **All future card games MUST extend `res://shared/cards/BaseCardView.gd` and use `res://shared/cards/cardstock_base.gdshader` — never build standalone card shaders or raw `StyleBoxFlat` cards.**
- Every playing card (Bluff, UNO, and all future card cartridges) MUST render via GPU SDF anti-aliased rounded corners (`fwidth()` smoothstep in shader) so rotated/fanned cards stay razor-sharp with zero jagged aliasing at `1200×2670`.
- Render a crisp `2px` `#FFFDF9` ivory outer rim on card backs (and UNO card faces) plus subtle grounded drop shadows so stacked or fanned cards visibly separate from each other and from any tabletop surface.
- Never tint standard playing card faces into muddy colors; use `BaseCardView.set_playable(bool)` and `disabled_amount` scrims so unplayable cards stay clean, opaque, and legible.

## 3. Zero Hardcoded Colors & Zero Layout Slop
- Every screen, modal, toast, player seat, and avatar badge MUST pull dynamically from centralized theme tokens—never leave hardcoded pastel/purple badges or dark-mode leftovers in light themes.
- Never ship orphan grid holes (always use balanced `2×2`, `2×3`, or `2×2 + 1` full-width grids), truncated labels (`…`), or jumpy tile heights.
- Always use bundled `Plus Jakarta Sans` typography with tabular numerals (`tnum`) and `4×` high-DPI `.svg` icons (`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`)—never blurry low-res raster glyphs.

## 4. Locked 60–120 FPS Mobile Performance
- **NEVER** use per-frame full-screen `BackBufferCopy` blur shaders behind open sheets or active gameplay.
- **ALWAYS** share cached `ShaderMaterial` instances across cards in the same visual state to preserve Godot 2D draw-call batching (never allocate unique per-card shader materials across 20+ cards).
- Keep `show_fps_overlay = false` by default, `quit_on_go_back = false`, and Portrait lock (`SCREEN_SENSOR_PORTRAIT`) for card tables.

## 5. Fair-Play Bot Sandbox
- Every Bot AI MUST receive a strict read-only `Observation` snapshot containing **only** its own hand + public table state.
- Bots must be structurally incapable of peeking at opponent hands or deck order, enforced and verified continuously by automated zero-peeking unit tests.
