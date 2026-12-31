---
title: "Build and Autobanking"
id: 1
slug: "build-and-autobanking"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: build
---

# Baseline Specification: Build and Autobanking

## Summary

The baseline root Makefile builds `obj/quickstart.gbc` with GBDK-2020, Game Boy Color mode, MBC5 with RAM and battery, and automatic ROM banking. This specification reconstructs the build and banking behavior present at the baseline HEAD; it did not exist when that behavior was implemented.

## Scope

Covered are the root `Makefile`, compiler/linker flags, source and include selection, ROM outputs, autobanking markers, generated-asset banking, and the `run`/`romusage` workflows. Separating the framework from examples is explicitly out of scope and requires a future spec.

## Implemented Behavior

### Build Flow

- `INCLUDE`, `LIB`, and `CPATH` are cleared to avoid toolchain interference.
- `GBDK_HOME` defaults to `$(HOME)/gbdk`; `lcc`, `png2asset`, and `romusage` are read from its `bin/` directory.
- `PYTHON` prefers `python3` and then `python`. Emulator selection supports Windows, `EMULICIOUS_HOME`, system binaries, and a local `Emulicious.jar`.
- `make all` creates object directories and links C files from `src/lib/src`, `src/game`, `src/game/states`, `src/game/sprites`, and root `res/*.c` into `obj/quickstart.gbc`.
- `make all` does **not** regenerate assets. Root `res/*.c` files are build inputs; nested definition files are not automatic build dependencies.

### Compiler and Linker Flags

```makefile
LCCFLAGS = -Wl-yt0x1B -Wm-yc -Wl-j -Wl-yoA -Wm-ya4 -autobank -Wb-ext=.rel -Wb-v
```

The Makefile documents these as MBC5+RAM+battery (`0x1B`), CGB mode, joined output, automatic bank-area sizing, an autobanking allocator heuristic, automatic bank assignment, `.rel` relocation files, and verbose banker output. These meanings are recorded from project documentation, not independently re-verified against every GBDK release.

### Banking Model

- Bank 0 is documented as a fixed 16 KiB region at `0x0000-0x3FFF`; the switchable window is `0x4000-0x7FFF`.
- `#pragma bank 255` is an autobank assignment marker, not a literal final bank number.
- `main.c` and the inspected library implementations have no bank pragma. All four game states and both game-specific sprite-logic files use `#pragma bank 255`.
- Exported game-sprite functions use `BANKREF()`, `BANKED`, and `BANKREF_EXTERN()`. State callbacks are static; each exported `const GameState` uses `BANKREF()` and `BANKREF_EXTERN()` instead.
- Background and font writers always emit autobanking markers. Sprite generation defaults `USE_AUTOBANK` to true but can omit them. Current player and enemy definitions set it to false, and Bank-0 `main.c` directly loads their tiles and palettes.
- Project documentation correctly warns that reading autobanked const data does not automatically switch ROM banks.

## Public Interfaces and Data

| Interface | Baseline behavior |
|---|---|
| `GBDK_HOME` | Selects the GBDK-2020 installation |
| `EMULICIOUS_HOME` | Selects the directory containing Emulicious |
| `EMULICIOUS` | Overrides the emulator command |
| `PYTHON` | Overrides the Python interpreter |
| `make all` | Builds `obj/quickstart.gbc` |
| `make generate` | Regenerates assets from Python definitions |
| `make convert` | Contains a separate `png2asset` workflow; see limitations |
| `make run` | Builds and launches the ROM in Emulicious |
| `make romusage` | Reports ROM bank usage |
| `make clean` | Removes `obj/` |
| `make clean-generated` | Removes seven manually listed generated asset bases from `res/` |

## Current Coupling and Limitations

- The Makefile hardcodes the Quickstart product name, game source directories, root `res/`, and generated asset list. It is not an independent framework build.
- Every current header is a dependency of every object. The `src` compilation rule uses `INCLUDES`; the root `res` rule does not.
- `make convert` names absent input `res/background.png` (with `res/background.c` as the output) and omits current `bg_gameplay` assets. `PNG_ASSETS` has similar drift and is unused. This target was not run and must not be described as working for all current assets.
- No `SWITCH_ROM` call was found in the inspected game/library C files. Current cross-bank data access and callback/trampoline behavior were not independently runtime-verified.
- Documentation that says all generated assets are autobanked is too broad because sprite generation is conditional.

## Evidence and Verification

### Source Evidence

- [Makefile](../../../Makefile#L6-L78) — tool selection, flags, sources, includes, and asset lists.
- [Makefile targets](../../../Makefile#L80-L139) — build, generation, conversion, run, usage, and clean behavior.
- [Autobanking documentation](../../../README.md#autobanking) and [shared agent guide](../../../docs/agent-instructions.md).
- [Main](../../../src/game/main.c#L1-L78), [state machine](../../../src/lib/src/state_machine.c#L1-L34), and representative [player logic](../../../src/game/sprites/sprite_player.c#L1-L15).
- [Player definition](../../../res/sprites/player/definition.py) and [enemy definition](../../../res/sprites/enemy/definition.py) — current `USE_AUTOBANK=False` settings.

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Clean temporary build with `GBDK_HOME=/Users/klee/.local/share/gbdk` | PASS; produced `quickstart.gbc` |
| 2026-12-31 | `romusage` on that ROM | ROM_0: 3,771 bytes used (23%); ROM_1: 10,924 bytes used (67%) |
| 2026-12-31 | Emulator and physical hardware | Not run; runtime banking behavior remains source-derived |
| 2026-12-31 | `make convert` | Not run; current input list is stale as noted above |

The build used `/Users/klee/.local/share/gbdk`; its temporary object directory was removed after inspection.

## Documentation Discrepancies

- README ROM-usage numbers are examples, not measurements of this baseline. The measured values are recorded above.
- Broad statements that all generated assets receive autobanking conflict with conditional sprite generation and the current player/enemy outputs.

## References

- [Asset Pipeline baseline](../005-asset-pipeline/spec.md)
- [State Machine baseline](../002-state-machine/spec.md)
- [PR #9: autobanking](https://github.com/kadraman/GBDK-QuickStart/pull/9)
- [GBDK-2020](https://github.com/gbdk-2020/gbdk-2020)
