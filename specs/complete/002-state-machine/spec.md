---
title: "State Machine"
id: 2
slug: "state-machine"
status: complete
origin: reconstructed
baseline: "01086b532598ac0709568366ad8b0cc46d449956"
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "N/A"
area: library
---

# Baseline Specification: State Machine

## Summary

The baseline provides a small callback-driven state machine with `init`, `update`, and `cleanup` callbacks. Its generic mechanism is colocated with a hardcoded registry and enum for the four Quickstart states. This is a reconstruction of that implementation, not a pre-implementation specification.

## Scope

Covered are `src/lib/include/states.h`, `src/lib/src/state_machine.c`, the main-loop call pattern, and the exported state-descriptor pattern. Game-specific transition rules are covered by the [Quickstart Game baseline](../007-quickstart-game/spec.md).

## Implemented Behavior

- `GameState` contains three function pointers: `init`, `update`, and `cleanup`.
- `GameStateID` currently defines `STATE_TITLE_SCREEN = 0`, `STATE_GAMEPLAY = 1`, `STATE_GAME_OVER = 2`, and `STATE_WIN = 3`.
- A static array registers `state_title`, `state_gameplay`, `state_gameover`, and `state_win` in that order. `STATE_COUNT` is derived from the array size.
- `switch_state(new_state)` casts the ID to `uint8_t` for its bounds check. Ordinary byte values greater than or equal to `STATE_COUNT` return without changing state. Wider values can pass after truncation and are then used unmodified to index `states[]`, so the implementation does not establish safe bounds for every possible input. For accepted IDs, it calls the current state's `cleanup` when present, updates the current ID and pointer, then calls the new state's `init` when present. Transitioning to the same state still performs cleanup followed by init.
- `run_current_state()` calls the current state's `update` when both the pointer and callback are present. Before the first switch, the static NULL pointer makes it a no-op. The state machine itself does not call `vsync()`.
- `main.c` selects `STATE_TITLE_SCREEN`, then repeatedly calls `vsync()` followed by `run_current_state()`.
- State implementations are autobanked and expose a `const GameState` with `BANKREF()`/`BANKREF_EXTERN()`. The Bank-0 state machine stores their pointers and invokes callbacks through function pointers.

## Public Interfaces and Data

```c
typedef struct {
    void (*init)(void);
    void (*update)(void);
    void (*cleanup)(void);
} GameState;

void switch_state(GameStateID new_state);
void run_current_state(void);
```

The same public header also declares the four example state IDs and four example `GameState` objects, so these are not independent framework interfaces.

## Current Coupling and Limitations

- The framework header owns the Quickstart enum and extern declarations; the framework implementation includes `state_win.h` and hardcodes all four states.
- There is no runtime registration or example-supplied state count. Another game cannot reuse the machine without editing framework files.
- The bounds check truncates `new_state` to `uint8_t` but array indexing uses the original value. A wider value that truncates to a valid byte can therefore index outside `states[]`.
- Callback invocation through the current Bank-0/autobanked descriptor pattern was not independently runtime-verified. No claim is made here about trampoline correctness.
- There is no public current-state getter or automated state-machine test suite in the baseline.

## Evidence and Verification

### Source Evidence

- [states.h](../../../src/lib/include/states.h#L1-L34) — callback type, example enum, public functions, and state declarations.
- [state_machine.c](../../../src/lib/src/state_machine.c#L1-L34) — registry, bounds check, cleanup/init ordering, and update dispatch.
- [main.c](../../../src/game/main.c#L64-L78) — initial state and frame loop.
- [state_title.h](../../../src/game/states/state_title.h) and [state_title.c](../../../src/game/states/state_title.c) — exported descriptor example.
- [README state-machine section](../../../README.md#state-machine).

### Checks Actually Performed

| Date | Check | Result |
|---|---|---|
| 2026-12-31 | Source and header inspection | Confirmed the registry, enum values, callback order, and main-loop pattern described above |
| 2026-12-31 | Clean ROM build | PASS; details in [Build and Autobanking](../001-build-and-autobanking/spec.md) |
| 2026-12-31 | State-transition emulator session | Not run; transitions were not independently exercised |
| 2026-12-31 | Automated state-machine tests | None found in the baseline |

## Documentation Discrepancies

- README introduces a “simple three-state machine” while its diagram and the code contain four states: title, gameplay, game over, and win.
- Treating `states.h` as a generic framework header would be incorrect at this baseline because it also exposes all four Quickstart states.

## References

- [Build and Autobanking baseline](../001-build-and-autobanking/spec.md)
- [Quickstart Game baseline](../007-quickstart-game/spec.md)
