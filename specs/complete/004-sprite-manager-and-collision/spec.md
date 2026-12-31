---
title: "Sprite Manager and Collision"
id: 4
slug: "sprite-manager-and-collision"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: library
---

# Baseline Specification: Sprite Manager and Collision

## Summary

The baseline provides a static 16-entry logical sprite pool, OAM update helpers, sprite-to-sprite AABB collision, and tilemap query/collision helpers. Several coordinate, visibility, and banking contracts are implicit or inconsistent. This specification reconstructs the actual algorithms and their limitations.

## Scope

Covered are `sprite_manager.h/.c`, `sprite.h/.c` collision behavior, and current gameplay call patterns. Sprite animation is covered by [Sprite and Animation](../003-sprite-and-animation/spec.md), and generated collision lists by [Asset Pipeline](../005-asset-pipeline/spec.md).

## Implemented Behavior

### Pool Lifecycle and OAM

- `SPRITE_MANAGER_MAX` is `16U`, backed by static `_pool[16]` storage.
- `sprite_manager_init()` clears only each entry's `active` byte. It does not hide OAM entries or clear other fields.
- `sprite_manager_alloc()` scans for the first inactive entry, initializes dimensions/tile data, zeroes hitboxes, position, animation frame/counter, and custom data, sets `anim_speed = 8`, marks the entry active, and returns its pointer. It returns `NULL` when full.
- The caller supplies `obj_id` and `num_objs`; the manager does not allocate or validate hardware OAM IDs. Current player and enemy init functions dereference the allocation result without checking for `NULL`.
- `sprite_manager_free()` is NULL-safe, clears `active`, and calls `move_sprite(obj_id + i, 0, 0)` for every `i < num_objs`.
- `sprite_manager_update_hw()` is a no-op for NULL/inactive sprites. Otherwise it computes 8-bit `world - camera + 8` for X and `world - camera + 16` for Y. For `num_objs >= 2`, it moves exactly two objects, placing the second eight pixels right. It does not update tiles, properties, or animation.

### Sprite-to-Sprite Collision

- `sprites_collide()` first rejects either inactive sprite. It resolves each hitbox independently, using zero width/height as a fallback to full width/height.
- Overlap tests are strict: touching edges return 0.
- Coordinates and final sums are cast to `uint8_t`; there is no wide-coordinate overflow handling and no NULL-pointer check.
- `sprite_manager_first_collision()` rejects NULL/inactive input, skips the identical pointer, and returns the first colliding entry in pool order.
- Current gameplay directly calls `sprites_collide(player_get_sprite(), enemy_get_sprite())`; it does not use `sprite_manager_first_collision()`.

### Tile Queries and Collision

- `sprite_manager_tile_at()` converts pixel X with `>> 3`. It returns 0 for a NULL map or out-of-range column. `tile_row` is intentionally not validated.
- `sprite_manager_tile_collision()` computes an 8-pixel tile range from explicit `world_x16` plus hitbox and from `world_y`, clamps the end column/row, and linearly searches the supplied tile-ID list.
- The tile helper has no direction parameter. Callers impose solid versus one-way behavior by choosing different lists and check sites.
- Current generated landing/down IDs are `[12,13,14,15,17,18]`; full-solid IDs are `[12,13,14,15,18]`. Player uses the solid list for lateral/ceiling checks and the down list for landing.

## Public Interfaces and Data

The public header declares:

- `sprite_manager_init`, `sprite_manager_alloc`, `sprite_manager_free`, and `sprite_manager_update_hw`.
- `sprite_manager_first_collision`, `sprite_manager_tile_at`, and `sprite_manager_tile_collision`.
- `sprites_collide` in [sprite.h](../../../src/lib/include/sprite.h).

Scalar manager arguments are `uint8_t` except explicit `uint16_t world_x16` parameters and pointers. See [sprite_manager.h](../../../src/lib/include/sprite_manager.h) for the complete signatures and caller contracts.

## Current Coupling and Limitations

- Pool size is fixed at compile time and uses static storage; it is not example-configurable without editing the header.
- `num_objs` documentation simultaneously describes consecutive hardware slots and a pool-slot count. Implementation uses it for OAM loops and moves exactly two objects when it is at least two.
- `active` controls both pool ownership and documented visibility. Player can hide OAM while remaining active; enemy clears it off-screen. Hiding OAM therefore does not necessarily disable collision or release a pool entry.
- AABB arithmetic is 8-bit and can overflow. `sprites_collide()` has no NULL check, tile rows are unvalidated, and current game init calls do not check allocation failure.
- Player and enemy store screen-relative X in a field documented as world-space, so collision compares those screen-relative values.
- Tile helpers accept raw ROM pointers without a bank argument or explicit `SWITCH_ROM`; cross-bank safety was not runtime-verified.
- A gameplay comment says `MIN_WORLD_X` comes from `sprite_player.c`, but that file defines `MAX_WORLD_X` and related limits; the actual fallback is literal `8U`.

## Evidence and Verification

### Source Evidence

- [sprite_manager.h](../../../src/lib/include/sprite_manager.h) and [sprite_manager.c](../../../src/lib/src/sprite_manager.c).
- [sprite.h](../../../src/lib/include/sprite.h) and [sprite.c](../../../src/lib/src/sprite.c).
- [state_gameplay.c](../../../src/game/states/state_gameplay.c#L337-L348) — current direct AABB call.
- [sprite_player.c](../../../src/game/sprites/sprite_player.c#L153-L158) and [sprite_enemy.c](../../../src/game/sprites/sprite_enemy.c#L81-L106) — tile-list call patterns.
- [Gameplay definition](../../../res/backgrounds/gameplay/definition.py#L361-L383) and [generated collision arrays](../../../res/bg_gameplay.c#L157-L169).

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Algorithm and call-site inspection | Confirmed pool, OAM, AABB, and tile-helper behavior above |
| 2026-12-31 | Clean ROM build | PASS; see [Build and Autobanking](../001-build-and-autobanking/spec.md) |
| 2026-12-31 | Collision edge-case tests, emulator, physical hardware | Not run; overflow edges, collision feel, and banking remain unverified |

## Documentation Discrepancies

- `num_objs` and `active` comments in `sprite.h` do not consistently match implementation and current usage.
- [docs/agent-instructions.md](../../../docs/agent-instructions.md) shows manager APIs such as `sprite_manager_add`, `sprite_update_oam`, and `sprite_manager_remove`; the actual public names are `sprite_manager_alloc`, `sprite_manager_update_hw`, and `sprite_manager_free`.
- The `MIN_WORLD_X` source comment in gameplay does not match the player constants or literal fallback.

## References

- [Sprite and Animation baseline](../003-sprite-and-animation/spec.md)
- [Asset Pipeline baseline](../005-asset-pipeline/spec.md)
- [Quickstart Game baseline](../007-quickstart-game/spec.md)
- [Build and Autobanking baseline](../001-build-and-autobanking/spec.md)
