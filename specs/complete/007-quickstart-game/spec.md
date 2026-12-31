---
title: "Quickstart Game"
id: 7
slug: "quickstart-game"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: gameplay
---

# Baseline Specification: Quickstart Game

## Summary

The baseline Quickstart application is a four-state Game Boy Color game with a side-scrolling pitfall level, animated player and patrol enemy, score/timer/lives HUD, and win/game-over screens. This specification records observed implementation behavior, including likely defects and unverified assumptions; it does not endorse every behavior as an intended requirement.

## Scope

Covered are state flow, controls, attempt initialization, scoring, timer, damage/lives, winning, level geometry, player/enemy behavior, and scrolling. Rendering assignments are covered by [GBC Rendering and Text](../006-gbc-rendering-and-text/spec.md), and reusable mechanisms by the framework baselines.

## Implemented Behavior

### State Flow and Controls

| Current state | Observed trigger | Next state |
|---|---|---|
| Title | START is held (`joypad() & J_START`) | Gameplay |
| Gameplay | Player world X is at least 368 | Win |
| Gameplay | Timer is already zero at update entry | Game Over |
| Gameplay | Pit/death handling leaves zero lives | Game Over |
| Gameplay | Nonfatal pit or DIED event | Gameplay cleanup and full reinitialization |
| Win or Game Over | Newly pressed START | Title |

Title's prompt toggles every 30 updates. Gameplay attempts one-pixel movement per update while LEFT or RIGHT is held, subject to world limits and collision checks; blocked movement leaves the position unchanged. Newly pressed A **or** B jumps when the player is not already jumping or dying. Gameplay does not use START as pause.

### Attempt Initialization

Every gameplay init sets camera, score, and cooldown to zero; lives to 3; timer to 3600; displayed seconds to 60; player to `(20,64)`; enemy to `(160,72)`; and loads the initial 32 map columns.

### Timer and Score

- The timer decrements once per gameplay update. Game over occurs when an update begins with the counter already zero.
- Displayed seconds are `time_remaining / 60`. `00` first appears when `time_remaining` changes from 60 to 59 frames; in an uninterrupted run, the zero-entry game-over branch occurs 60 updates later.
- Score increments only for `PLAYER_EVENT_JUMPED`, not for walking off an edge, enemy contact, or the finish position.
- The HUD displays four decimal score digits, effectively the low four digits of the 16-bit score.

### Damage, Lives, Death, and Winning

- In the JUMP state, `world_y >= 160` emits `PLAYER_EVENT_FELL_GAP`. Gameplay decrements lives, then selects game over at zero or full gameplay reinitialization otherwise. The DIE state emits `PLAYER_EVENT_DIED` through its separate completion path.
- Active player/enemy AABB overlap with zero cooldown and a non-dying player decrements lives, starts death, and sets a 60-update cooldown. There is no stomp-specific branch.
- Death starts with vertical velocity `-8` and uses a two-frame gravity interval. DIED is emitted after more than 120 death updates or when `world_y >= 160`; gameplay then selects game over at zero lives or reinitialization.
- The win check is `player_get_world_x16() >= 368`. It occurs after player/death/pit handling and enemy update but before enemy collision. It is an X-coordinate test, not flag-tile contact or a Y-aware collision.

### Level Geometry

| Feature | Observed baseline |
|---|---|
| Map | 48×18 tiles = 384×144 pixels; visible width 20 tiles; maximum camera X 224 |
| Ground | Row 10 uses tile 12; rows 11–13 use tile 18; rows 14–17 use tile 13 |
| Pits, inclusive | Columns 10–12 (3 tiles), 21–24 (4), and 34–38 (5) |
| Solid platform tiles | Row 9, columns 7, 27, 28, and 42; these form three contiguous groups |
| One-way ledges | Row 6, columns 12, 25, and 36 |
| Full-solid IDs | `[12,13,14,15,18]` |
| Landing-only addition | ID 17 |
| Finish flag | Row 9, column 46, derived from X=368; column 47 is the last map column |

Tile 14 is defined but unused in the current map. Tile 16 is absent from both collision lists.

### Player and Enemy

- The player is a logical 16×16 sprite driven as two 8×16 OBJs with a 16×16 collision width. States are IDLE, WALK, JUMP, and DIE.
- A button jump starts at velocity `-5`; normal JUMP gravity advances every three frames. Walking off support enters JUMP with velocity `0`, and landing uses the landing-surface list. Death starts at velocity `-8` with gravity every two frames.
- `PLAYER_EVENT_FELL_GAP` is emitted only from the JUMP branch when `world_y >= 160`; DIE instead emits `PLAYER_EVENT_DIED` after more than 120 death updates or at `world_y >= 160`.
- Player animations are idle 1 frame/speed 20, walk 3/8, jump 2/1, and die 1/20. Left facing swaps tile positions and applies `S_FLIPX` to both OBJs.
- The enemy starts at `(160,72)`, initially moves right, and has nominal patrol bounds X=10…180. Solid-wall or missing-ground tests reverse direction.
- `enemy_update()` has no vertical physics. Off-screen X `< -8` or `> 168` hides the OBJ and deactivates collision.

### Scrolling and Streaming

- Camera movement is one pixel per update when player screen X is `>100` or `<60`, clamped to 0…224.
- The hardware ring receives initial columns 0–31. Subsequent updates stream at most one column to `level_col % 32`, writing all 18 rows in VRAM banks 0 and 1.
- A derived minimum world X limits left movement to protect ring contents.

## Public Interfaces and Data

- Generated [bg_gameplay.h](../../../res/bg_gameplay.h) supplies map dimensions, tiles, map, attributes, and collision arrays.
- Generated [player.h](../../../res/player.h) and [enemy.h](../../../res/enemy.h) supply tile counts and animation constants.
- `sprite_player.h` and `sprite_enemy.h` expose the game-specific initialization, update, and state-query functions used by gameplay.
- Manual synchronization points include finish X=368, HUD Y=112, left scroll limit 60, state enum order versus the state registry, and enemy tile base versus `PLAYER_TILE_COUNT`.

## Current Coupling and Limitations

- **Ordinary nonfatal losses reset lives to 3.** `gameplay_init()` sets `lives = 3`; nonfatal pit and DIED paths call `switch_state(STATE_GAMEPLAY)`, whose cleanup followed by initialization restores that value. Enemy damage decrements lives and then uses the same DIED path, so ordinary nonfatal losses cannot accumulate from 3 to 0 across attempts in current source. Runtime design intent and game feel remain untested.
- **Timer display has an off-by-one appearance.** The first decrement changes the initial displayed 60 to 59 immediately. `00` first appears when `time_remaining` changes from 60 to 59 frames; in an uninterrupted run, the zero-entry game-over branch occurs 60 updates later.
- The win condition is only an X-coordinate test, not contact with the flag tile.
- Generated enemy idle animation is unreachable in current C: `_enemy_is_idle` starts at zero and has no setter.
- Level traversability, collision feel, real-time duration, and completion of the level were not tested.
- VBlank/LCD-write safety and cross-bank data/callback correctness were not established statically or at runtime.
- The Makefile and shared headers collocate this game with the reusable library; see [State Machine](../002-state-machine/spec.md) and [Build and Autobanking](../001-build-and-autobanking/spec.md).

## Evidence and Verification

### Source Evidence

- [state_gameplay.c](../../../src/game/states/state_gameplay.c) — initialization, timer, score, HUD, streaming, damage, and win logic.
- [sprite_player.c](../../../src/game/sprites/sprite_player.c) — controls, physics, animation, camera, falling, and death.
- [sprite_enemy.c](../../../src/game/sprites/sprite_enemy.c) — patrol, collision, and off-screen behavior.
- [Gameplay definition](../../../res/backgrounds/gameplay/definition.py) and [generated gameplay assets](../../../res/bg_gameplay.c).
- [state_title.c](../../../src/game/states/state_title.c), [state_win.c](../../../src/game/states/state_win.c), and [state_gameover.c](../../../src/game/states/state_gameover.c).
- [README feature list](../../../README.md#features) and [state diagram](../../../README.md#state-machine).

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Static source and generated-map inspection | Confirmed the behavior and geometry above; all 864 map and attribute entries matched the definition |
| 2026-12-31 | Clean ROM build and `romusage` | PASS; see [Build and Autobanking](../001-build-and-autobanking/spec.md) |
| 2026-12-31 | Asset regeneration | C/H matched; decoded PNG content matched but bytes differed; see [Asset Pipeline](../005-asset-pipeline/spec.md) |
| 2026-12-31 | Emulator playthrough and physical hardware | Not run; traversability, timing, visual behavior, and runtime design intent/game feel remain unverified; the lives reset itself is source-confirmed |

## Documentation Discrepancies

- README says “three-state machine” while four states exist.
- README's `lives=0 → Game Over` diagram does not expose the observed reinitialization behavior that restores lives after ordinary nonfatal losses.
- README documents one-way air platforms generally but omits the three ledges' count and locations; the four solid platform tiles form three contiguous groups.
- README's finish-flag summary does not capture that the implementation uses only player world X.
- Gameplay comments refer to `background.c/.h` and 18 or 17 tiles, while current generated assets are named `bg_gameplay` and contain 19 tiles.
- README's 16×16 sprite geometry description conflicts with current four-tile frames and two 8×16 OBJs.

## References

- [State Machine baseline](../002-state-machine/spec.md)
- [Sprite and Animation baseline](../003-sprite-and-animation/spec.md)
- [Sprite Manager and Collision baseline](../004-sprite-manager-and-collision/spec.md)
- [GBC Rendering and Text baseline](../006-gbc-rendering-and-text/spec.md)
