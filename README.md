<div align="center">

<img src="hub/assets/branding/logo_mark.svg" alt="Pocket Play logo" width="96" />

# Pocket Play

Tactile, offline-first Android card game hub built in Godot 4.8 — featuring **Bluff** and a 4-mode **UNO** suite with ENet LAN multiplayer, SDF cardstock rendering, and zero-peeking Bot AI.

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![Android arm64-v8a](https://img.shields.io/badge/Android-arm64--v8a-3DDC84?style=flat-square&logo=android&logoColor=black)
![ENet LAN](https://img.shields.io/badge/Multiplayer-ENet%20LAN-FF5A36?style=flat-square)
![Test Suites](https://img.shields.io/badge/Headless%20Tests-9%20Suites-2EC27E?style=flat-square)
![License: MIT](https://img.shields.io/badge/License-MIT-F5A623?style=flat-square)

<br />

[![Download APK v1.0.0](https://img.shields.io/badge/Download%20APK-v1.0.0%20(arm64--v8a)-FF5A36?style=for-the-badge&logo=android&logoColor=white)](https://github.com/shreyansh-deb/pocket-play-hub/releases/latest)

</div>

---

## Install on Android

1. Download **`pocket-play-v1.0.0-arm64.apk`** from the [Latest GitHub Release](https://github.com/shreyansh-deb/pocket-play-hub/releases/latest) (or install via **Orion Store** / **Obtainium** using this repository URL — `fastlane` metadata is included).
2. Open the `.apk` on any **Android 9+ (`arm64-v8a`)** device and allow installation from your browser or file manager.
3. **Offline-first & LAN-ready:** No account, sign-in, or internet connection required. Play solo against zero-peeking AI bots anywhere, or host/join local **LAN** rooms over shared Wi-Fi or a phone hotspot.

---

## Screenshots

Captured on device (`1200×2670`, Android `arm64-v8a`) with the app's FPS overlay turned off (`fps_overlay = false`):

<div align="center">
<table>
  <tr>
    <td align="center">
      <img src="docs/screenshots/01_hub_bluff_spruce.png" alt="Pocket Play Hub in Midnight Spruce" width="240" /><br />
      <sub><b>Hub — Bluff (Midnight Spruce)</b></sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/02_theme_selector.png" alt="Appearance & Options 5-Theme Selector" width="240" /><br />
      <sub><b>5-Theme Editorial Selector</b></sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/03_bluff_gameplay.png" alt="Bluff Gameplay Table" width="240" /><br />
      <sub><b>Bluff Match &amp; Challenge Dock</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/screenshots/04_uno_hub_modes.png" alt="UNO Hub 4-Mode Selector" width="240" /><br />
      <sub><b>UNO 4-Mode Hub</b></sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/05_uno_gameplay_no_mercy.png" alt="UNO Show 'Em No Mercy Table" width="240" /><br />
      <sub><b>UNO Show 'Em No Mercy</b></sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/06_light_theme_caramel.png" alt="Caramel x Baby Blue Light Theme" width="240" /><br />
      <sub><b>Caramel &times; Baby Blue Light Mode</b></sub>
    </td>
  </tr>
</table>
</div>

---

## Included Games

### Bluff
- **Rulesets (`BluffConfig`):** `Indian Free-Rank`, `Sequential A-to-K`, and `Custom` rule presets (`1–4` decks up to `208` total cards, `2–6` players, configurable caller scope and per-turn card limits).
- **Challenge Flow (`BluffMatchController`):** `2.8s` Bluff Challenge grace window (`BLUFF_CHALLENGE_GRACE_SEC = 2.80`), perspective card-flip reveal strip (`card_flip.gdshader`), and pooled penalty card sweep.
- **Bot AI v3.0 (`BluffBotAI` + `BotMemory`):** Asymmetric zero-peeking bot decision engine tracking per-player claims, pass contradictions, impossible rank counts, and rolling trust weights.

### UNO 4-Mode Suite (`UnoRuleset` + `UnoEngine`)
All four UNO variants share one core state machine, table UI, and LAN match controller:
- **UNO Classic:** `108` cards, `2–8` players, `Wild +4` legality challenge, `UNO!` shoutout and `+2` catch penalty, official point scoring to `500`.
- **UNO Show 'Em No Mercy:** `168` cards, `2–6` players, `25`-card Mercy Rule knockout, escalating `+2 / +4 / +6 / +10` draw stacking HUD, `7`'s Swap, `0`'s Pass, `Skip Everyone`, `Discard All`, `Wild Reverse +4`, and `Wild Color Roulette`.
- **UNO Flip:** `112` double-sided Light & Dark cards, `2–8` players, `Draw One`, `Draw Five`, `Wild Draw Color`, and authentic opposite-side card backs on the draw pile and opponent hands.
- **Liar's UNO:** `112` cards including dedicated `LIAR'S WILD` cards, `2–6` players, face-down claim plays, `Call Liar!` challenges, and reveal flips.

---

## Engineering & Design Highlights

- **Shared Cardstock Foundation (`BaseCardView` + `cardstock_base.gdshader`):**
  Unified `5:7` card proportions (`0.714`) rendered with `fwidth()` SDF anti-aliased rounded corners, procedural linen micro-grain, crisp `2 px` `#FFFDF9` ivory outer rims, uniform unplayable scrims, and shared cached `ShaderMaterial` keys so large hands batch into minimal GPU draw calls.
- **GPU-Transformed Hand Scroller (`HandTrayScroller`):**
  Replaces `ScrollContainer` panning with sub-pixel `hand_strip.position.x` transforms (`0` per-frame `Container` relayout), `14 px` tap-vs-drag threshold, 3-sample smoothed velocity with exponential coasting, `0.35x` edge rubber-banding, and off-screen card visibility culling (`~12–15` cards rendered on a 26-card hand).
- **Centralized 5-Theme Semantic System (`ThemeManager`):**
  `Midnight Spruce` (default), `Bitter Espresso`, `Coral × Mid Navy`, `Cyprus × Sand`, and full Light Mode `Caramel × Baby Blue`, driving every Hub card, gameplay seat, modal sheet, and complementary card back with bundled `Plus Jakarta Sans` (`tnum`) and high-DPI SVGs.
- **Host-Authoritative ENet LAN Multiplayer (`NetworkManager` + `LanDiscovery`):**
  Automatic UDP port `45678` LAN discovery beacons, `RoomLobby` config sync, optional AI bot backfill, mid-match disconnect bot takeover, and QR join flow.
- **Zero-Peeking AI Isolation:**
  Both Bluff and UNO bots operate strictly on public table state plus their own private hand, continuously verified by automated zero-peeking mutation tests.

---

## Project Structure

```text
pocket-play-hub/
├── .agent/rules/pocket-play-anti-slop.md   # Permanent UI, shader, perf & fair-play rules
├── docs/
│   ├── DESIGN_BIBLE.md                     # Visual architecture & motion specs
│   └── screenshots/                        # Device-captured showcase PNGs
├── fastlane/metadata/android/en-US/        # Orion Store / Fastlane listing & screenshots
├── hub/
│   ├── autoload/                           # GameRegistry, ThemeManager, ViewportManager, Motion, NetworkManager
│   ├── assets/                             # Branding SVGs, Plus Jakarta Sans fonts, UI icons
│   ├── scenes/                             # BootSplash, HubMain, LanBrowser, RoomLobby
│   ├── shaders/                            # table_surface, table_vignette, specular_rim, backdrop_blur
│   └── ui/                                 # ToastBanner, ToggleSwitch, UiIcon, QrCodeGenerator
├── shared/cards/                           # BaseCardView, cardstock_base.gdshader, HandTrayScroller
├── games/
│   ├── bluff/                              # core/, ai/, audio/, shaders/, ui/, scenes/, BluffMatchController
│   └── uno/                                # core/ (UnoRuleset, UnoEngine), ai/, audio/, assets/, ui/, scenes/
├── tests/                                  # 9 automated Godot headless test suites
├── export_presets.cfg                      # Android arm64-v8a preset (com.studio.pocketplayhub)
└── project.godot                           # Godot 4.8 Mobile Vulkan configuration
```

---

## Running & Testing

### Open in Godot 4.8
Import or open `project.godot` in **Godot 4.8** (`Mobile` Vulkan renderer, `412×412` expandable canvas scaling). Entry scene is `res://hub/scenes/BootSplash.tscn`.

### Run All 9 Headless Test Suites
```bash
godot --headless --path . --import --quit

for suite in \
  tests/test_bluff_engine.gd \
  tests/test_bluff_bots.gd \
  tests/test_uno_engine.gd \
  tests/test_uno_no_mercy.gd \
  tests/test_uno_flip.gd \
  tests/test_uno_liars.gd \
  tests/test_lan_multiplayer.gd \
  tests/test_mobile_responsive.gd \
  tests/test_hub_launch.gd; do
  godot --headless --path . -s "$suite" || exit 1
done
```

### Export Android `arm64-v8a` APK
Ensure Android export templates for `4.8.stable` are installed (`export_presets.cfg` configures preset `"Android ARM64"` targeting `arm64-v8a`):
```bash
mkdir -p build
godot --headless --path . --export-debug "Android ARM64" build/pocketplayhub-arm64.apk
```

---

## License

Released under the [MIT License](LICENSE).
