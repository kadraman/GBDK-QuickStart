---
title: "Asset Pipeline"
id: 5
slug: "asset-pipeline"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: assets
---

# Baseline Specification: Asset Pipeline

## Summary

The baseline uses definition-driven Python generators to produce indexed PNG previews and GBDK C/H assets for backgrounds, fonts, and animated sprites. The generators are reusable in principle, but discovery and output paths are hardcoded to the repository root `res/`. This specification reconstructs that pipeline and its actual output; it was not written before implementation.

## Scope

Covered are `tools/generate_assets.py`, the three definition-driven generators, `tools/gbc_asset_builder.py`, current definitions under `res/`, and generated C/H/PNG formats. The separate `png2asset` Makefile workflow is documented only where its current behavior can be established statically.

## Implemented Behavior

### Discovery and Output

- With no arguments, each generator sorts and processes immediate `definition.py` children of `res/backgrounds`, `res/fonts`, or `res/sprites`.
- Explicit definition paths are resolved against the caller's current working directory.
- `REPO_ROOT` is derived from each generator's own `__file__`; generated output is always written to `<repo>/res`, regardless of the definition's location.
- `make generate` calls the background, font, and sprite generators in that order. `make all` does not invoke generation.

### Definition Interfaces

| Asset | Required fields | Optional fields / defaults |
|---|---|---|
| Background | `NAME`, `TILES`, `TILEMAP_FLAT`, `PALETTE_COLORS`, `MAP_W`, `MAP_H`, `ATTR_MAP` | `COLLISION_TILE_DOWN_IDS`, `COLLISION_TILE_IDS` |
| Font | `NAME`, `FONT_BITMAPS`, `PALETTE_COLORS`, `PNG_PALETTE` | `EXTRA_DEFINES` |
| Sprite | `NAME`, `PALETTE`, `ANIMATIONS` | `PIXEL_CHARS`, `SIZE='8x16'`, `ANIM_SPEEDS`, `USE_AUTOBANK=True` |

### Generated Formats

- Tiles are 8×8, 2bpp, and 16 bytes per tile. Each row emits its low bitplane then high bitplane, with bit 7 as the leftmost pixel.
- C data uses uppercase `0x..U` literals, 16 bytes per line; palettes use `RGB8(...)` with four colors per line. PNG previews are Pillow indexed-color (`P` mode) images.
- Background previews use the first eight palette entries and a +4 pixel offset for nonzero attribute palette bits, making that path specifically two-palette-oriented. Font previews are 16 glyphs wide.
- Sprite tile order is significant: `16x16` emits four tiles (`left-top`, `left-bottom`, `right-top`, `right-bottom`); `8x8` emits content plus a blank tile; `8x16` emits top then bottom.
- Animated sprite headers expose tile/palette counts, tiles per frame, and per-animation start, frame count, and optional speed constants.
- Background/font generation always emits autobanking markers. Sprite markers are conditional on `USE_AUTOBANK`; see [Build and Autobanking](../001-build-and-autobanking/spec.md).

### Current Generated Assets

| Asset | Baseline data |
|---|---|
| `bg_gameplay` | 19 tiles, 2 palettes, 48×18 map; map and attribute arrays have 864 entries |
| `bg_title` | 10 tiles, 2 palettes, 20×18 map |
| `bg_gameover` | 8 tiles, 2 palettes, 20×18 map |
| `bg_win` | 10 tiles, 2 palettes, 20×18 map |
| `font` | 101 tiles, 1 palette; extra offsets for spade, club, heart, diamond, and cursor |
| `player` | 28 tiles, 4 tiles/frame; idle, walk, jump, and die animations |
| `enemy` | 8 tiles, 2 tiles/frame; idle and walk animations |

## Public Interfaces and Data

```bash
make generate
python3 tools/gen_background.py [definition.py ...]
python3 tools/gen_font.py [definition.py ...]
python3 tools/gen_sprite.py [definition.py ...]
```

Generated headers expose asset-specific tile counts, palette counts, dimensions, animation constants, and fixed-size arrays. Current consumers include Bank-0 `main.c`, autobanked game states, and game-specific player/enemy modules.

## Current Coupling and Limitations

- Output is hardcoded to root `res/`; a definition in another directory does not relocate generated output.
- `GENERATED_ASSETS`, `PNG_ASSETS`, and `convert` are separate manual lists and can drift from discovered definitions.
- `make convert` uses absent `background.png` as input, names `background.c` as output, and omits `bg_gameplay`; it was not run and is not a verified current workflow.
- Background preview generation is limited by its two-palette-oriented pixel offset logic.
- The finish position `368` is duplicated in the gameplay Python definition and C code.
- `font_palettes` is generated, but current states use file-local font palettes in slot 2 instead.
- Regenerated PNG bytes differed from the checked-in files. No repeated-generation comparison was performed, so run-to-run determinism is not established; decoded content was equivalent in the checked comparison.

## Evidence and Verification

### Source Evidence

- [Master generator](../../../tools/generate_assets.py), [background generator](../../../tools/gen_background.py), [font generator](../../../tools/gen_font.py), and [sprite generator](../../../tools/gen_sprite.py).
- [Asset builder](../../../tools/gbc_asset_builder.py) — tile encoding, PNG output, C/H writers, sprite ordering, and banking markers.
- Generated headers: [gameplay](../../../res/bg_gameplay.h), [title](../../../res/bg_title.h), [gameover](../../../res/bg_gameover.h), [win](../../../res/bg_win.h), [font](../../../res/font.h), [player](../../../res/player.h), and [enemy](../../../res/enemy.h).
- Current definitions under [res/backgrounds](../../../res/backgrounds), [res/fonts](../../../res/fonts), and [res/sprites](../../../res/sprites).

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | `make generate` from a temporary `git archive` of baseline HEAD | PASS; generator completed successfully |
| 2026-12-31 | Compare regenerated C/H with HEAD | All generated C/H files matched byte-for-byte |
| 2026-12-31 | Compare all seven regenerated PNGs with HEAD | Decoded pixels, dimensions, palettes, and metadata matched; PNG binary bytes and file sizes differed |
| 2026-12-31 | Static gameplay map comparison | All 864 map entries, 864 attribute entries, and generated collision arrays matched the current Python definition |
| 2026-12-31 | `make convert`, emulator, physical hardware | Not run |

## Documentation Discrepancies

- README suggests editing PNGs and then running `make generate`; current generators construct PNGs from Python definitions and overwrite them rather than consuming edited PNGs.
- README's uppercase-filename claim conflicts with lowercase `NAME` values and generated lowercase filenames.
- README describes a 16×16 logical sprite as two stacked 8×8 tiles; the builder and current player header use four tiles per frame.
- Several extension instructions refer to variables and `out_dir` edits that do not match the current definition-driven scripts.
- Gameplay comments mention `background.c/.h` and 18 or 17 tiles, while the actual name is `bg_gameplay` and the generated header contains 19 tiles.
- Broad claims that every generated asset is autobanked ignore conditional sprite generation.

## References

- [Build and Autobanking baseline](../001-build-and-autobanking/spec.md)
- [Sprite and Animation baseline](../003-sprite-and-animation/spec.md)
- [Quickstart Game baseline](../007-quickstart-game/spec.md)
