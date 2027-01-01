---
title: "Framework and Example Separation"
id: 8
slug: "framework-example-separation"
status: planned
origin: original
baseline: ""
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2027-01-01"
issue: "https://github.com/kadraman/GBDK-QuickStart/issues/10"
area: build
---

# Feature Specification: Framework and Example Separation

Status values: `draft` | `specified` | `planned` | `in-progress` | `complete` | `superseded` | `wont-do`. See [the spec process](../../README.md#status-lifecycle).

## Summary

Separate the reusable GBDK framework from the Quickstart game so that the repository root contains framework code, public headers, shared build logic, and generic tools, while each game lives under `examples/`. Move the current game to `examples/quickstart/` and add an independent `examples/minimal/` consumer. Preserve Quickstart behavior and explicit asset generation while making framework, example, and asset ownership unambiguous.

## Problem Statement

The current root Makefile hardcodes Quickstart source directories, assets, ROM name, and cartridge flags. The public state header and state-machine implementation also hardcode the four Quickstart states, game sprites live beside the reusable library, and asset generators always write to root `res/`. Another game therefore cannot consume the framework without editing framework files or sharing Quickstart's asset and state definitions.

This coupling makes the advertised framework/library boundary unclear and leaves reusability unverified. The separation must be structural and tested, not just a documentation change.

## Requirements

### Framework Ownership

- Root `include/`, `src/`, `framework.mk`, and `tools/` MUST contain only reusable public interfaces, framework implementations, shared build logic, and generic asset tooling.
- Framework files MUST NOT include or depend on example states, player/enemy logic, Quickstart assets, or paths under `examples/`.
- Public framework headers MUST be self-contained and MUST NOT include example-owned headers.
- An example Makefile MUST supply its own source files, asset files, ROM name, and cartridge configuration to the shared build logic.

### Example Ownership and Independence

- `examples/quickstart/` MUST own the current `main.c`, game states, player/enemy modules, asset definitions, generated assets, and example Makefile.
- `examples/minimal/` MUST own a distinct static-screen example, its state definitions, assets, and Makefile. It MUST NOT require Quickstart source or assets.
- Each example MUST build successfully when the other example directory is unavailable.
- Generated C/H files for both examples MUST be checked in and sufficient for direct `make all` builds without running generators.
- Generated PNG previews for both examples MUST be checked in for asset preservation; they are previews, not build inputs.

### Build and Developer Surface

- `framework.mk` MUST provide common GBDK tool selection, public include paths, compilation rules, and autobanking support. Example Makefiles MUST own project-specific source/asset lists and cartridge flags.
- `make -C examples/quickstart all` and `make -C examples/minimal all` MUST build their respective ROMs with a valid `GBDK_HOME` directly from a fresh export using checked-in C/H, before any generator invocation.
- Both examples MUST provide `all`, `generate`, `run`, `romusage`, `clean`, `clean-generated`, and `clean-all` targets with behavior equivalent to the corresponding current root targets.
- Quickstart MUST also retain the legacy `convert` target as an example-owned target with path updates only. It MUST remain documented as stale and unverified; repairing it is out of scope. Minimal NEED NOT provide `convert`.
- The root Makefile MUST only delegate `all`, `generate`, `convert`, `run`, `romusage`, `clean`, `clean-generated`, and `clean-all` to `examples/quickstart/`; it MUST NOT compile sources or enumerate game assets itself. Every one of those current public root commands MUST remain a Quickstart alias.
- Root and example-local `make all` MUST NOT regenerate assets. Generation MUST remain an explicit `make generate` operation for the selected example.
- Generic generators MUST accept an example-local definition/output root and MUST NOT hardcode output to repository-root `res/` or contain a Quickstart-specific asset list.

### State and Public APIs

- The generic `GameState` callback mechanism MUST accept example-supplied state IDs, descriptors, and count. Quickstart's enum, extern declarations, and registry MUST move into `examples/quickstart/`.
- Existing generic sprite, collision, and rendering API names and behavior SHOULD remain unchanged unless a change is required for independence. Any public API change MUST be documented in the implementation plan and migration guide.
- Quickstart controls, state transitions, scoring, timer, lives, collision, animation, and rendering behavior MUST remain unchanged by the separation.

### Minimal Example

- The minimal example MUST display a static screen identifying itself and use an example-owned state with the framework's public interfaces.
- It MUST NOT include Quickstart gameplay, player, enemy, score, timer, lives, or asset definitions.
- Its presence MUST be validated as an independence check, not treated as a second copy of Quickstart.

### Documentation

- `README.md`, `docs/agent-instructions.md`, `AGENTS.md`, `CONTRIBUTING.md`, and VS Code include/task configuration MUST describe the new paths and commands, including canonical example-local targets, every retained root alias, and the legacy `convert` limitation.
- `specs/STATUS.md` MUST index this spec and assign the next available ID after 008.

### Non-Goals

- Gameplay redesign or fixes to Quickstart physics, timer, lives, collision feel, palettes, VRAM writes, or level geometry.
- General autobanking/trampoline redesign, fixed bank numbers, dynamic allocation, new audio, or new hardware features.
- Repair or redesign of the stale `make convert` workflow.
- Changes to generated tile, map, palette, animation, or collision data formats except where required by example-local paths.

## Proposed Solution

### Behavior

Make dependencies point only from examples to the framework:

```text
example Makefile -> framework.mk -> root include/ and src/
example definitions -> generic root tools/ -> example res/
```

The framework MUST NOT point back to an example. The proposed layout is:

```text
include/                         # Public framework headers
src/                             # Reusable framework implementations
framework.mk                     # Shared GBDK build logic
tools/                           # Generic asset generators
examples/
├── quickstart/
│   ├── Makefile
│   ├── src/                     # Current game main, states, and sprites
│   └── res/                     # Current definitions and generated assets
└── minimal/
    ├── Makefile
    ├── src/                     # Independent static-screen example
    └── res/                     # Minimal example assets
```

### Player or Developer Surface

| Surface | Current | Proposed |
|---|---|---|
| Public framework headers | `src/lib/include/` | `include/` |
| Framework implementations | `src/lib/src/` | `src/` |
| Quickstart game code | `src/game/` | `examples/quickstart/src/` |
| Quickstart assets | root `res/` | `examples/quickstart/res/` |
| Shared build logic | root `Makefile` | `framework.mk` plus example Makefiles |
| Canonical build | `make all` | `make -C examples/quickstart all` |
| Quickstart ROM | `obj/quickstart.gbc` | `examples/quickstart/obj/quickstart.gbc` |
| Root commands | Build Quickstart directly | Delegate to Quickstart example |

Existing public header names SHOULD remain usable through the framework include path. Player-facing Quickstart controls and visuals MUST NOT change.

### Asset and Build Surface

- Move current definitions and generated outputs into `examples/quickstart/res/`; place minimal-only definitions and outputs in `examples/minimal/res/`.
- Refactor generator CLIs to derive or accept the example asset root. Running generation for one example MUST NOT write into another example or root `res/`.
- Preserve current generated C/H data and decoded PNG content. Binary PNG differences alone are not a behavior change, consistent with the baseline evidence.
- Quickstart MUST retain Game Boy Color mode, MBC5 with RAM and battery, and automatic ROM banking. Minimal MUST choose its own cartridge configuration rather than inheriting Quickstart-only RAM/battery requirements.
- Preserve Bank-0 rules for `main.c`, interrupt handlers, and core framework code; preserve documented autobanking for game states, game-specific sprites, and large assets. Do not assign fixed bank numbers.
- Preserve conditional sprite autobanking and the explicit-generation behavior documented in the baseline specs.

### Examples

```bash
# Direct builds from checked-in C/H, before any generator invocation.
make -C examples/quickstart clean all
make -C examples/minimal clean all

# Canonical example-local generation, usage, and emulator targets.
make -C examples/quickstart generate
make -C examples/quickstart romusage
make -C examples/quickstart run
make -C examples/minimal generate
make -C examples/minimal romusage
make -C examples/minimal run

# Root Quickstart aliases; the validation matrix below covers every target.
make all
make generate
make run
make romusage
make clean
make clean-generated
make clean-all

# Legacy Quickstart alias: path migration only, not repaired or verified.
make convert
```

## Implementation Plan

### Areas Touched

- `include/` and `src/` for framework-owned headers and implementations.
- `framework.mk`, root `Makefile`, and example Makefiles.
- `examples/quickstart/` and `examples/minimal/`.
- `tools/` and example-local `res/` definition/output trees.
- `README.md`, `docs/`, `AGENTS.md`, `CONTRIBUTING.md`, `.vscode/`, and `specs/STATUS.md`.

### Step-by-Step Plan

1. Move reusable public headers and implementations to root `include/` and `src/`; remove example declarations and includes from framework files.
2. Extract shared build rules into `framework.mk`, create example-owned Makefiles, and reduce the root Makefile to Quickstart delegation.
3. Move Quickstart game code and assets into `examples/quickstart/`; make generators example-local and regenerate/review outputs.
4. Move the Quickstart enum and framework-header extern declarations into the example, move the registry out of framework `state_machine.c`, keep descriptor definitions with their relocated example-owned state implementations, and define the example-supplied state interface.
5. Add the independent minimal example and prove that each example builds without the other.
6. Update documentation, agent guidance, and VS Code paths/tasks.
7. Run build, asset, ROM-usage, independence, and emulator validation; document any unrun checks.

### Backward Compatibility

- Root `all`, `generate`, `convert`, `run`, `romusage`, `clean`, `clean-generated`, and `clean-all` MUST remain Quickstart aliases. The legacy `convert` alias retains only its path-moved, stale Quickstart implementation and MUST NOT be described as repaired or verified; minimal has no `convert` requirement.
- Canonical commands and ROM/output paths change as shown above. Root aliases use the Quickstart example's output paths rather than preserving root `obj/` and `res/` locations.
- Custom projects must update framework include paths and move game-specific source, state, and asset lists out of framework files.
- Public API changes, especially the state-supplied registry interface, MUST be listed with exact before/after examples in the implementation plan.
- Generated Quickstart C/H files SHOULD remain byte-for-byte identical. Any path-only generated-comment difference MUST be identified separately from data changes; decoded PNG content MUST remain equivalent.

### Hardware and Compatibility Considerations

- Review ROM_0/ROM_1 usage against the baseline measurements of 3,771 and 10,924 bytes respectively; banking layout may change, so exact equality is not required, but unexpected growth MUST be investigated.
- Verify that moving descriptors, callbacks, and const data does not introduce unverified cross-bank accesses. Do not claim runtime banking correctness from compilation alone.
- No intentional VBlank, LCD-write, input, or timing changes are allowed. Emulator differences and physical-hardware behavior must be recorded separately.

## Testing Strategy

### Automated Tests

- Add a host-side dependency check that rejects example-specific includes, symbols, asset names, and `examples/` paths in root framework files.
- Build each example directly from a fresh isolated export containing only the framework and that example, using checked-in C/H before any generator invocation. This MUST prove both independence from the other example and the no-generator build prerequisite.
- Build the root Quickstart alias from a fresh export before generation as well.
- After the direct-build checks, regenerate in separate disposable exports and compare Quickstart C/H data and decoded PNG content with the pre-move outputs. Repeat generation for minimal and verify that neither example writes into the other or root `res/`.
- Exercise every root alias and canonical example-local target in the matrix below. Run generation and cleaning targets only in disposable exports. Inspect legacy `convert` paths and delegation only; do not claim that conversion passed.

### Emulator and Hardware Scenarios

- Quickstart: title screen, START into gameplay, movement/jumping, pit and enemy damage, HUD updates, win, and game over.
- Minimal: initial static screen and continued frame-loop stability.
- Run Emulicious smoke tests when available and physical Game Boy Color hardware when accessible. Record any scenario not run.

### Required Validation Commands

Run the `all` and `romusage` rows first in fresh exports using checked-in C/H, before any `generate`, `clean-generated`, or `clean-all` row. Repeat `all` after generation and compare the outputs. Run generation and cleaning rows only in disposable exports.

| Target | Quickstart | Minimal | Root Quickstart alias |
|---|---|---|---|
| `all` | `make -C examples/quickstart clean all` | `make -C examples/minimal clean all` | `make clean && make all` |
| `romusage` | `make -C examples/quickstart romusage` | `make -C examples/minimal romusage` | `make romusage` |
| `generate` | `make -C examples/quickstart generate` | `make -C examples/minimal generate` | `make generate` |
| `run` when an emulator is available | `make -C examples/quickstart run` | `make -C examples/minimal run` | `make run` |
| `clean` | `make -C examples/quickstart clean` | `make -C examples/minimal clean` | `make clean` |
| `clean-generated` | `make -C examples/quickstart clean-generated` | `make -C examples/minimal clean-generated` | `make clean-generated` |
| `clean-all` | `make -C examples/quickstart clean-all` | `make -C examples/minimal clean-all` | `make clean-all` |
| `convert` (legacy) | `make -C examples/quickstart convert` — inspect paths only; do not execute or claim a pass | Not provided | `make convert` — inspect delegation only; do not execute or claim a pass |

Document any check that could not be run rather than claiming it passed.

## Migration Path

1. Replace framework include paths such as `src/lib/include` with the new root `include/` path.
2. Include `framework.mk` from the example Makefile and move project name, cartridge flags, source lists, and asset lists into that example.
3. Move example definitions, generated C/H, and PNG previews into the example's `res/`. Verify a direct `make all` from a fresh export before running its explicit `make generate` target; then regenerate and review the diff.
4. Move the Quickstart enum and framework-header extern declarations into the example, move the registry out of framework `state_machine.c`, and keep descriptor definitions with their relocated example-owned state implementations. Apply any documented state API migration.
5. Update scripts, documentation, and VS Code tasks from root `obj/quickstart.gbc` and root `res/` to the example-local paths, covering every retained root alias and example-local target in the validation matrix, including the legacy `convert` limitation.

## Implementation Checklist

- [ ] Behavior and acceptance criteria are unambiguous
- [ ] Framework and example ownership boundaries are enforced
- [ ] Implementation is complete in the planned areas
- [ ] Asset definitions and generated outputs are synchronized
- [ ] Both examples build independently
- [ ] Tests were added or updated where practical
- [ ] `make all` passes from fresh exports for both examples without generation and for the root alias
- [ ] Every retained target in the validation matrix was exercised or its limitation documented
- [ ] `make romusage` was reviewed for both examples
- [ ] Required emulator scenarios passed or limitations are documented
- [ ] User-facing docs and `specs/STATUS.md` are updated

## Future Enhancements

None proposed in this spec.

## Approved Decisions

- On 2027-01-01, the example-supplied `int16_t` state registration API, `framework.mk` variables/object mappings, generator contract, and temporary forced-bank evidence gate were approved in [plan.md](plan.md) and [tasks.md](tasks.md).

## Open Questions

- The minimal example's exact text and palette presentation may be chosen during implementation without changing its static-screen acceptance criteria.

## Evidence and Verification

This is an original proposal, not a reconstructed baseline. No implementation, build, asset regeneration, emulator run, or hardware test has been performed for spec 008.

On 2026-12-31, source inspection covered the root `Makefile`, current framework/game layout, state machine, and asset generators. Current behavior and prior check results are referenced from the reconstructed baselines below rather than repeated as new validation.

## References

- [GitHub issue #10](https://github.com/kadraman/GBDK-QuickStart/issues/10)
- [Build and Autobanking baseline](../../complete/001-build-and-autobanking/spec.md)
- [State Machine baseline](../../complete/002-state-machine/spec.md)
- [Asset Pipeline baseline](../../complete/005-asset-pipeline/spec.md)
- [Quickstart Game baseline](../../complete/007-quickstart-game/spec.md)
- [Current Makefile](../../../Makefile)
- [Current asset generator](../../../tools/generate_assets.py)
- [Spec process](../../README.md)
