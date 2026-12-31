---
title: "GBC Rendering and Text"
id: 6
slug: "gbc-rendering-and-text"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: library
---

# Baseline Specification: GBC Rendering and Text

## Summary

The baseline uses GBC background and sprite palettes, per-state backgrounds, and a gameplay HUD window. Gameplay streaming and `draw_text()` explicitly select VRAM bank 0 for tile patterns/maps and bank 1 for attributes. Fixed-screen initializers rely on existing bank-0 selection for tile patterns/maps before selecting bank 1 for attributes, and `main()`'s initial tile loads also rely on existing bank selection. Palette assignments and tile offsets are largely fixed by the Quickstart example. This specification reconstructs those assignments and their limitations.

## Scope

Covered are palette ownership, VRAM tile layout, background attribute writes, text drawing, fixed screens, the gameplay HUD, and player/HUD interaction. Game rules are covered by the [Quickstart Game baseline](../007-quickstart-game/spec.md).

## Implemented Behavior

### Palette Assignments

| Resource | Baseline assignment |
|---|---|
| BKG palettes 0–1 | Per-state background palettes |
| BKG palette 2 | Per-state font palette; `draw_text()` hardcodes attribute `0x02` |
| BKG palette 3 | HUD dark navy/white/grey, initialized in `main()` |
| BKG palette 4 | HUD dark navy/red for hearts, initialized in `main()` |
| OBJ palette 0 | Player |
| OBJ palette 1 | Enemy |

Each state supplies its own background tiles, map, attributes, and palettes plus a state-local font palette. All four states load the same generated `font_tiles` array.

### VRAM and Attribute Writes

- Gameplay streaming and `draw_text()` explicitly select `VBK_REG = 0` for tile indices/maps and `VBK_REG = 1` for attributes, then restore bank 0. Fixed-screen initializers write tile data and maps before selecting bank 1 for attributes and restoring bank 0; they rely on the existing bank selection rather than establishing bank 0 themselves.
- Gameplay loads 19 background tiles at slots 0–18 and the shared 101 font tiles immediately afterward, starting at slot 19.
- OBJ data contains 28 player tiles followed by 8 enemy tiles. Player uses OBJ slots 0/1 and enemy uses slot 2; the enemy tile base depends on `PLAYER_TILE_COUNT`.
- Title, game-over, and win use independent 20×18 background maps and state-local font palettes, while sharing the generated `font_tiles` array. Their initializers write background/font tiles and the map before selecting bank 1 for attributes and restoring bank 0.

### Text and HUD

- `draw_text(x, y, str, tile_offset)` writes ASCII tile indices in VRAM bank 0, then writes attribute `0x02` for the same span in bank 1 before restoring bank 0.
- Title, game-over, and win call `draw_text()` with their state-local slot-2 palettes. Gameplay's HUD does not use `draw_text()` or palette 2: `hud_write_text()` writes only the `SCORE: ` and `LIVES: ` labels with `HUD_PAL = 3`; score/time updates also write palette-3 attributes directly; and `hud_update_lives()` writes heart/space tiles and assigns `HUD_RED_PAL = 4` directly with `set_win_tile_xy()`.
- Gameplay places a cleared 20×4 window at `move_win(7, 112)`.
- HUD row 1 contains `SCORE:`, four digits at X=7–10, and `TIME: XX` at X=12–19. Row 2 contains `LIVES:` and three heart/space positions at X=7–9.
- Gameplay shows the window and its cleanup deliberately leaves it visible; win and game-over hide it.
- When computed player hardware Y is at least 112, player OBJs are moved to `(0,0)` to hide them beneath the window.

## Public Interfaces and Data

```c
void draw_text(uint8_t x, uint8_t y, const char *str, uint8_t tile_offset);
```

The interface accepts a tile offset but not a palette attribute; palette 2 is fixed by the implementation. Palette arrays and generated tile/map/attribute arrays are consumed directly by `main.c` and state implementations.

## Current Coupling and Limitations

- Palette slots, VRAM tile offsets, OBJ assignments, HUD position, and window dimensions are shared manual contracts between `main.c`, states, sprite modules, and generated assets.
- `FONT_FIRST_TILE` is each state's background tile count, so there is no single fixed font VRAM base across states.
- Hiding player OBJs does not clear the logical sprite's `active` flag; this alone does not disable AABB collision.
- `font_palettes` is generated but unused by current game C code; states use private font palettes instead.
- `draw_text()` performs no NULL check, clipping, character validation, preservation of prior attribute bits, or preservation of the prior VBK value; it forces VBK back to 0.
- HUD Y=112 is duplicated in gameplay and player code. Enemy tile base depends on `PLAYER_TILE_COUNT`.
- Initial tile loads in `main()` and fixed-screen initializers, including title init, do not explicitly select VBK bank 0 before their tile-data/map writes; they rely on the existing bank selection. The initial title switch occurs after `DISPLAY_ON` but before the first loop `vsync()`, while title init writes VRAM.
- Static inspection does not establish VBlank/LCD-write safety. `main()` calls `vsync()` once before the state callback, after which gameplay performs scrolling, streaming, input, HUD, player, and enemy work. SCX is written before `player_update()` changes the camera.
- Visual palette/layer output, HUD artifact avoidance, and physical-hardware behavior were not verified during reconstruction.

## Evidence and Verification

### Source Evidence

- [utils.c](../../../src/lib/src/utils.c) and [utils.h](../../../src/lib/include/utils.h) — text tile and attribute writes.
- [main.c](../../../src/game/main.c) — shared HUD and OBJ palette setup and sprite tile loading.
- [state_gameplay.c](../../../src/game/states/state_gameplay.c) — VRAM layout, streaming, HUD, and window behavior.
- [sprite_player.c](../../../src/game/sprites/sprite_player.c) — camera and player/HUD interaction.
- [state_title.c](../../../src/game/states/state_title.c), [state_gameover.c](../../../src/game/states/state_gameover.c), and [state_win.c](../../../src/game/states/state_win.c) — fixed-screen initialization.
- Generated [gameplay](../../../res/bg_gameplay.h), [font](../../../res/font.h), [player](../../../res/player.h), and [enemy](../../../res/enemy.h) headers.
- [README GBC color features](../../../README.md#gbc-color-features).

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Source and generated-header inspection | Confirmed the assignments and data flow documented above |
| 2026-12-31 | Clean ROM build and `romusage` | PASS; see [Build and Autobanking](../001-build-and-autobanking/spec.md) |
| 2026-12-31 | Emulator visual inspection and physical hardware | Not run; no visual or timing claim is made |

## Documentation Discrepancies

- README's pattern-data versus attribute-bank distinction matches the inspected writes, but its sprite-geometry description conflicts with the current four-tile player frames and two 8×16 OBJ implementation.
- A generated font comment says the font palette is loaded at slot 2, while current states use file-local palettes rather than `font_palettes`.
- `utils.h` calls palette 2 “black text,” but `draw_text()` only selects the slot; its actual text color is state-dependent (warm white on title, white on game-over, and black on win). Gameplay loads a black slot-2 font palette but does not use it for the visible HUD; HUD text uses palette 3 and hearts use palette 4 through the helper/direct-write paths described above.
- README's statement that sprite code hides the player beneath the HUD does not mention that logical collision activity remains enabled.

## References

- [Asset Pipeline baseline](../005-asset-pipeline/spec.md)
- [Sprite and Animation baseline](../003-sprite-and-animation/spec.md)
- [Quickstart Game baseline](../007-quickstart-game/spec.md)
- [Pan Docs](https://gbdev.io/pandocs/)
