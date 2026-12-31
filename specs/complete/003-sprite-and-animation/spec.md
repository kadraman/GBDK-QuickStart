---
title: "Sprite and Animation"
id: 3
slug: "sprite-and-animation"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: library
---

# Baseline Specification: Sprite and Animation

## Summary

The baseline shares an 8-bit `Sprite` data structure and AABB helper, while animation timing, tile selection, flipping, and OAM policy are implemented mainly by the Quickstart player/enemy modules and generated assets. There is no generic `sprite_init()` or shared animation-step API in the baseline library. This specification reconstructs that division.

## Scope

Covered are `Sprite`, generated sprite constants and tile layouts, and current player/enemy animation behavior. Pool management and collision algorithms are covered by [Sprite Manager and Collision](../004-sprite-manager-and-collision/spec.md); asset encoding is covered by [Asset Pipeline](../005-asset-pipeline/spec.md).

## Implemented Behavior

### Shared Data Type

Every scalar field in `Sprite` is `uint8_t`:

- Hardware and position: `obj_id`, `num_objs`, `world_x`, `world_y`.
- Dimensions and hitbox: `width`, `height`, `hitbox_x`, `hitbox_y`, `hitbox_w`, `hitbox_h`.
- Tiles and animation: `tile_base`, `tiles_per_frame`, `anim_frame`, `anim_counter`, `anim_speed`.
- Lifecycle and extension: `active` and `custom_data[4]`.

`sprite.h` itself declares only `sprites_collide()`; it does not declare shared initialization, animation-step, flip, or palette functions.

### Hardware and Generated Animation Data

- `main()` selects global `SPRITES_8x16` mode.
- A 16×16 generated frame contains four tiles in `left-top`, `left-bottom`, `right-top`, `right-bottom` order and is displayed using two side-by-side 8×16 OBJs.
- An 8×8 enemy frame is stored as content plus a blank tile for the lower half of an 8×16 hardware object.

| Asset | Tiles / frame | Animation constants (`start / frames / speed`) |
|---|---:|---|
| Player | 28 tiles / 4 | idle `0/1/20`; walk `4/3/8`; jump `16/2/1`; die `24/1/20` |
| Enemy | 8 tiles / 2 | idle `0/2/16`; walk `4/2/10` |

### Runtime Animation and Flipping

- Player idle/walk advances `anim_counter` and wraps using the generated frame count. Jump selects a frame from vertical velocity; death selects a fixed tile. Generated jump/death speeds are not general runtime animation controls.
- Enemy initializes `anim_speed` to `ENEMY_ANIM_WALK_SPEED`. Its conditional logic can select idle start and frame count but never selects `ENEMY_ANIM_IDLE_SPEED`; the current zero idle flag means the walk path is always used.
- Player left facing swaps the two tile positions and sets or clears `S_FLIPX` on both OAM entries.
- Enemy preserves property byte `0x01` (GBC sprite palette slot 1) while changing flip. `main()` loads player palette slot 0 and enemy palette slot 1.
- Player and enemy public game functions are declared `BANKED`; these are example APIs, not generic framework animation APIs.

## Public Interfaces and Data

- [sprite.h](../../../src/lib/include/sprite.h) — shared `Sprite` layout and `sprites_collide()`.
- [player.h](../../../res/player.h) and [enemy.h](../../../res/enemy.h) — generated tile counts and animation constants.
- [sprite_player.h](../../../src/game/sprites/sprite_player.h) — example init/update/cleanup, accessors, death functions, and event flags `JUMPED=0x01`, `FELL_GAP=0x02`, `DIED=0x04`.
- [sprite_enemy.h](../../../src/game/sprites/sprite_enemy.h) — example init/update/cleanup/get-sprite functions.

## Current Coupling and Limitations

- Player uses OAM slots 0/1 directly; enemy uses slot 2. These are example policies, not framework allocation.
- Player stores `tile_base` but does not add it when selecting initial or animated tiles. Gameplay passes zero, so current behavior works; a nonzero player base is not honored. Enemy does add `PLAYER_TILE_COUNT`.
- `Sprite.world_x` is documented as world-space, but player and enemy store screen-relative X and collision compares those values.
- `active` is documented as active and visible, but player hides OAM while remaining active; enemy clears it off-screen. Visibility and pool ownership are therefore coupled.
- Generated enemy idle animation is unreachable in current C: `_enemy_is_idle` starts at zero and has no setter in the module. `ENEMY_ANIM_IDLE_SPEED` is also never selected; `anim_speed` remains at the walk speed.
- The shared 8-bit fields constrain coordinates, dimensions, and animation counters; wide world coordinates require example-specific side channels.

## Evidence and Verification

### Source Evidence

- [sprite.h](../../../src/lib/include/sprite.h) and [sprite.c](../../../src/lib/src/sprite.c).
- [main.c](../../../src/game/main.c#L53-L64) — palettes, tile loading, and hardware mode.
- [sprite_player.c](../../../src/game/sprites/sprite_player.c) and [sprite_enemy.c](../../../src/game/sprites/sprite_enemy.c) — actual animation, tile selection, OAM, and flipping.
- [player.h](../../../res/player.h), [enemy.h](../../../res/enemy.h), and their definitions under [res/sprites](../../../res/sprites).
- [Asset builder](../../../tools/gbc_asset_builder.py#L517-L557) — generated tile ordering.

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Source, header, and generated-constant inspection | Confirmed the APIs, layouts, constants, and coupling above |
| 2026-12-31 | Clean ROM build | PASS; see [Build and Autobanking](../001-build-and-autobanking/spec.md) |
| 2026-12-31 | Emulator animation/visual inspection and physical hardware | Not run; frame appearance and timing remain unverified |

## Documentation Discrepancies

- README describes a 16×16 logical sprite as two stacked 8×8 tiles; current generation and runtime use four tiles and two 8×16 OBJs.
- README advises passing generated tile counts as `tile_base`, but player tile selection does not honor a nonzero base.
- [docs/agent-instructions.md](../../../docs/agent-instructions.md) examples call `sprite_init`, `sprite_manager_add`, `sprite_update_oam`, and `sprite_manager_remove`; those APIs are not declared in the inspected public headers.
- `Sprite.world_x` and `active` comments do not match current player/enemy usage.

## References

- [Sprite Manager and Collision baseline](../004-sprite-manager-and-collision/spec.md)
- [Asset Pipeline baseline](../005-asset-pipeline/spec.md)
- [Quickstart Game baseline](../007-quickstart-game/spec.md)
