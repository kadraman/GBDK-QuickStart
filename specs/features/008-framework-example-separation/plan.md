# Implementation Plan: Framework and Example Separation

- Spec: [`spec.md`](spec.md)
- Spec ID: `008`
- Issue: [#10](https://github.com/kadraman/GBDK-QuickStart/issues/10)
- Tasks: [`tasks.md`](tasks.md)
- Plan status: `planned` — design approved on 2027-01-01; implementation has not started. Execute [`tasks.md`](tasks.md) in order, beginning with the pre-move evidence gate.

## Objectives

Implement spec 008 as a structural separation, not a documentation-only move:

1. Make root `include/`, `src/`, `framework.mk`, and `tools/` reusable and independent of every example.
2. Move Quickstart code and assets into `examples/quickstart/` while preserving its controls, state transitions, scoring, timer, lives, collision, animation, rendering, and conditional autobanking.
3. Add an independent `examples/minimal/` consumer with its own state, assets, generated outputs, Makefile, and cartridge configuration.
4. Preserve every current root command as a Quickstart alias, while making example-local commands canonical.
5. Prove direct builds from checked-in generated C/H before generation, independent example builds, generation isolation, target behavior, ROM usage, and emulator behavior.

## Non-Goals

- Gameplay redesign or fixes to physics, timer, lives, collision feel, palettes, VRAM writes, level geometry, or existing gameplay quirks.
- General autobanking/trampoline redesign, fixed bank numbers, dynamic allocation, new audio, or new hardware features. A banking failure found by the evidence gate requires a separate bug/spec and an explicit scope decision.
- Repairing or redesigning legacy `make convert`; it remains path-moved, stale, and unverified.
- Generated tile, map, palette, animation, or collision format changes except path-only generated-comment differences.
- Implementing spec 009 or any SFX runtime, changing the Codefence installation, fixing upstream Codefence issue #31, or changing FixBrief behavior/pricing.
- Rewriting reconstructed baseline history or treating historical build results as new validation.

## Required Design Decisions

### 1. Example-supplied state registration API

Root `include/states.h` will contain only generic types and dispatch declarations. It will include `<stdint.h>`, not `<gbdk/platform.h>`, so the framework state machine can also be host-tested.

```c
typedef int16_t GameStateID;

typedef struct {
    void (*init)(void);
    void (*update)(void);
    void (*cleanup)(void);
} GameState;

typedef struct {
    const GameState *const *entries; /* dense IDs: 0 .. count-1 */
    uint8_t count;                   /* caller contract: 1 .. 255 */
} GameStateRegistry;

#define GAMESTATE_COUNT(a) ((uint8_t)(sizeof(a) / sizeof((a)[0])))

void state_machine_init(const GameStateRegistry *registry);
void switch_state(GameStateID new_state);
void run_current_state(void);
```

Contracts:

- The example owns its enum, descriptor declarations, entry table, registry, count, and initial state ID. The framework includes no example header and contains no example registry.
- `state_machine_init()` is called once before the first `switch_state()` with a non-NULL registry and entry table having static storage duration for the program lifetime. The registry and entry table must be nonbanked Bank-0 data. Invalid registration is outside the initial API contract.
- Initialization clears the current descriptor and sets the current ID to `-1`; it does not initialize a state. The existing initial `switch_state()` still performs the first state's init.
- IDs are dense and zero-based. `switch_state()` rejects negative IDs and IDs greater than or equal to `count` **before** narrowing or indexing. Invalid IDs are no-ops and do not call cleanup. The guarantee covers values representable by `GameStateID` (`int16_t`), including values outside `uint8_t`. Inputs outside that type's range are outside the API contract and must not be used; for example, `65536` may be converted by the caller before function entry and is not guaranteed to be rejected. The `int16_t` domain covers every valid registry ID (`0 .. 254`), negative values, and the `-1` sentinel without requiring 32-bit work on GBDK.
- Preserve NULL callback checks, cleanup -> ID/pointer replacement -> init ordering, same-state cleanup/restart, and the main loop's `vsync()` placement. The framework does not call `vsync()` itself.
- Descriptors remain with their example-owned state implementations. Their existing autobanked descriptor/callback pattern is **not** declared safe by this API decision; the banking gate below is mandatory.

Exact Quickstart migration example:

```c
/* BEFORE: src/lib/include/states.h (framework-owned coupling). */
typedef enum {
    STATE_TITLE_SCREEN = 0,
    STATE_GAMEPLAY,
    STATE_GAME_OVER,
    STATE_WIN
} GameStateID;

BANKREF_EXTERN(state_title)
extern const GameState state_title;
BANKREF_EXTERN(state_gameplay)
extern const GameState state_gameplay;
BANKREF_EXTERN(state_gameover)
extern const GameState state_gameover;
BANKREF_EXTERN(state_win)
extern const GameState state_win;

/* BEFORE: src/lib/src/state_machine.c (framework-owned registry). */
static const GameState *states[] = {
    &state_title, &state_gameplay, &state_gameover, &state_win
};
#define STATE_COUNT (sizeof(states) / sizeof(states[0]))

/* AFTER: examples/quickstart/src/quickstart_states.h.
 * This header is self-contained; do not rely on include order. */
#include <gbdk/platform.h>
#include "states.h"

typedef enum {
    STATE_TITLE_SCREEN = 0,
    STATE_GAMEPLAY,
    STATE_GAME_OVER,
    STATE_WIN,
    QUICKSTART_STATE_COUNT
} QuickstartStateID;

BANKREF_EXTERN(state_title)
extern const GameState state_title;
BANKREF_EXTERN(state_gameplay)
extern const GameState state_gameplay;
BANKREF_EXTERN(state_gameover)
extern const GameState state_gameover;
BANKREF_EXTERN(state_win)
extern const GameState state_win;

extern const GameStateRegistry quickstart_registry;

/* AFTER: examples/quickstart/src/quickstart_states.c (no bank pragma). */
#include "quickstart_states.h"

static const GameState *const quickstart_entries[QUICKSTART_STATE_COUNT] = {
    &state_title,       /* 0 */
    &state_gameplay,    /* 1 */
    &state_gameover,    /* 2 */
    &state_win          /* 3 */
};

const GameStateRegistry quickstart_registry = {
    quickstart_entries,
    GAMESTATE_COUNT(quickstart_entries)
};

/* AFTER: examples/quickstart/src/main.c, before the existing first switch. */
#include "states.h"
#include "quickstart_states.h"

state_machine_init(&quickstart_registry);
switch_state(STATE_TITLE_SCREEN);
```

`examples/minimal/` will provide an equivalent self-contained example-owned header, entry table, registry, and count. The generic `states.h` remains independent of `<gbdk/platform.h>`; only example headers that use `BANKREF_EXTERN` include it.

This changes the public state-registration API and fixes the existing wide-ID bounds hazard. It does not change valid Quickstart IDs or transition behavior. No `SWITCH_ROM`, far-pointer, or dispatch-thunk redesign is authorized by this plan.

### 2. `framework.mk` variable interface

Each example captures `EXAMPLE_ROOT` from `MAKEFILE_LIST` **before** including `framework.mk`. The framework captures `FRAMEWORK_ROOT` from its own `MAKEFILE_LIST` entry; neither may rely on the caller's `CURDIR` for valid inputs. Every example-owned input, including all source/asset lists and generated-asset basenames, must be fully defined **before** the include. Roots and `EXAMPLE_SRCS`/`EXAMPLE_RES_SRCS` must be nonempty absolute paths; `EXAMPLE_RES_SRCS` may be derived from the already-defined absolute `EXAMPLE_RES_DIR` and `EXAMPLE_GENERATED_ASSETS`. Examples must not assign, append to, or override those inputs after the include. The immediate object mappings therefore cannot silently omit late inputs: `framework.mk` rejects empty/relative lists at inclusion, and host Makefile tests statically reject post-include input assignments as well as testing relative and late-definition fixtures.

After explicit nonempty guards for every required path variable and `EXAMPLE_NAME`, and after rejecting relative inputs, `framework.mk` normalizes roots, source lists, and object directories with Make's lexical `abspath` (which does not require generated files to exist), rejects every source outside its owned root, and asserts that every output is a contained `.o`. This accepts safe non-canonical paths only after normalization and rejects `..` escapes. Make also rejects generated basenames and `EXAMPLE_NAME` containing `/` or `..` before deriving asset/ROM paths; host tests enforce the full single-basename regex for both. Normalized generator, ROM, include, source, build, and object paths must remain under their documented framework/example/build roots. Host tests additionally use `Path.resolve()` on existing roots/sources to reject symlink escapes, recheck resolved containment after generation, and enforce `EXAMPLE_GENERATED_ASSETS` against `^[A-Za-z_][A-Za-z0-9_]*$` (including backslashes, absolute names, and every other invalid character). Thus missing generated C files remain parseable for `make generate`, while existing-file and generated-output escapes are tested rather than assumed away.

Example-owned inputs:

| Variable | Meaning |
|---|---|
| `EXAMPLE_ROOT` | Absolute example directory, captured before the include. |
| `EXAMPLE_NAME` | `quickstart` or `minimal`; a single basename matching `^[A-Za-z_][A-Za-z0-9_]*$`, used for the ROM name. |
| `EXAMPLE_SRC_DIR` | `$(EXAMPLE_ROOT)/src`. |
| `EXAMPLE_RES_DIR` | `$(EXAMPLE_ROOT)/res`; definition discovery and generated output root. |
| `EXAMPLE_SRCS` | Explicit example-owned C list, including main, registry, states, and game modules. |
| `EXAMPLE_RES_SRCS` | Nonempty absolute example asset C list, derived from the already-defined `EXAMPLE_GENERATED_ASSETS` and `EXAMPLE_RES_DIR` unless explicitly supplied before inclusion. |
| `EXAMPLE_INCLUDE_DIRS` | Example source/state/sprite/include and `EXAMPLE_RES_DIR` paths. |
| `EXAMPLE_LCCFLAGS` | Example CGB/cartridge flags only. |
| `EXAMPLE_GENERATED_ASSETS` | Generated basenames used for asset objects and `clean-generated`. |

Framework-owned or derived values:

| Variable | Derived value |
|---|---|
| `FRAMEWORK_ROOT` | Absolute repository root captured from `framework.mk`. |
| `FRAMEWORK_INCLUDE_DIR` | `$(FRAMEWORK_ROOT)/include` |
| `FRAMEWORK_SRC_DIR` | `$(FRAMEWORK_ROOT)/src` |
| `FRAMEWORK_TOOLS_DIR` | `$(FRAMEWORK_ROOT)/tools` |
| `FRAMEWORK_ASSET_GENERATOR` | `$(FRAMEWORK_TOOLS_DIR)/generate_assets.py` |
| `FRAMEWORK_SRCS` | Generic `$(FRAMEWORK_SRC_DIR)/*.c` only. |
| `FRAMEWORK_LCCFLAGS` | `-Wl-j -Wl-yoA -Wm-ya4 -autobank -Wb-ext=.rel -Wb-v` |
| `BUILD_DIR` | `$(EXAMPLE_ROOT)/obj` |
| `FRAMEWORK_OBJ_DIR` | `$(BUILD_DIR)/framework` |
| `EXAMPLE_OBJ_DIR` | `$(BUILD_DIR)/example` |
| `ASSET_OBJ_DIR` | `$(BUILD_DIR)/assets` |
| `ROM` | `$(BUILD_DIR)/$(EXAMPLE_NAME).gbc` |

Object mappings preserve relative subdirectories as well as separate top-level namespaces, so identical basenames in `states/` and `sprites/` cannot collide. Before the following validation section, `framework.mk` assigns every framework-owned/derived value in the table from the captured roots; callers supply only the example-owned inputs. Host tests exercise the guard section with each required variable empty and separately verify the derivation:

```make
ifeq ($(strip $(EXAMPLE_GENERATED_ASSETS)),)
$(error EXAMPLE_GENERATED_ASSETS must be fully defined before including framework.mk)
endif
UNSAFE_ASSET_NAMES := $(foreach name,$(EXAMPLE_GENERATED_ASSETS),$(if $(findstring /,$(name)),$(name),$(if $(findstring ..,$(name)),$(name))))
ifneq ($(strip $(UNSAFE_ASSET_NAMES)),)
$(error Unsafe generated asset basenames: $(strip $(UNSAFE_ASSET_NAMES)))
endif
REQUIRED_PATH_VARS := FRAMEWORK_ROOT EXAMPLE_ROOT FRAMEWORK_INCLUDE_DIR FRAMEWORK_SRC_DIR FRAMEWORK_TOOLS_DIR FRAMEWORK_ASSET_GENERATOR EXAMPLE_SRC_DIR EXAMPLE_RES_DIR EXAMPLE_INCLUDE_DIRS BUILD_DIR FRAMEWORK_OBJ_DIR EXAMPLE_OBJ_DIR ASSET_OBJ_DIR ROM
EMPTY_PATH_VARS := $(foreach var,$(REQUIRED_PATH_VARS),$(if $(strip $($(var))),,$(var)))
ifneq ($(strip $(EMPTY_PATH_VARS)),)
$(error Required path variables are empty: $(strip $(EMPTY_PATH_VARS)))
endif
ifeq ($(strip $(EXAMPLE_NAME)),)
$(error EXAMPLE_NAME must be fully defined before including framework.mk)
endif
UNSAFE_EXAMPLE_NAME := $(if $(findstring /,$(EXAMPLE_NAME)),$(EXAMPLE_NAME),$(if $(findstring ..,$(EXAMPLE_NAME)),$(EXAMPLE_NAME)))
ifneq ($(strip $(UNSAFE_EXAMPLE_NAME)),)
$(error EXAMPLE_NAME must be one safe basename: $(EXAMPLE_NAME))
endif
EXAMPLE_RES_SRCS ?= $(addprefix $(EXAMPLE_RES_DIR)/,$(addsuffix .c,$(EXAMPLE_GENERATED_ASSETS)))

ifeq ($(strip $(EXAMPLE_SRCS)),)
$(error EXAMPLE_SRCS must be fully defined before including framework.mk)
endif
ifeq ($(strip $(EXAMPLE_RES_SRCS)),)
$(error EXAMPLE_RES_SRCS must be fully defined before including framework.mk)
endif
ifeq ($(strip $(FRAMEWORK_SRCS)),)
$(error FRAMEWORK_SRCS must contain the generic framework C files)
endif
RELATIVE_ROOTS := $(filter-out /%,$(FRAMEWORK_ROOT) $(EXAMPLE_ROOT) $(FRAMEWORK_INCLUDE_DIR) $(FRAMEWORK_SRC_DIR) $(FRAMEWORK_TOOLS_DIR) $(FRAMEWORK_ASSET_GENERATOR) $(EXAMPLE_SRC_DIR) $(EXAMPLE_RES_DIR) $(EXAMPLE_INCLUDE_DIRS) $(BUILD_DIR) $(FRAMEWORK_OBJ_DIR) $(EXAMPLE_OBJ_DIR) $(ASSET_OBJ_DIR) $(ROM))
ifneq ($(strip $(RELATIVE_ROOTS)),)
$(error Roots and build directories must be absolute: $(RELATIVE_ROOTS))
endif
RELATIVE_INPUTS := $(filter-out /%,$(EXAMPLE_SRCS) $(EXAMPLE_RES_SRCS) $(FRAMEWORK_SRCS))
ifneq ($(strip $(RELATIVE_INPUTS)),)
$(error Source and asset inputs must be absolute: $(RELATIVE_INPUTS))
endif

# Lexical normalization keeps missing generated inputs parseable for generate.
FRAMEWORK_ROOT := $(abspath $(FRAMEWORK_ROOT))
EXAMPLE_ROOT := $(abspath $(EXAMPLE_ROOT))
FRAMEWORK_INCLUDE_DIR := $(abspath $(FRAMEWORK_INCLUDE_DIR))
FRAMEWORK_SRC_DIR := $(abspath $(FRAMEWORK_SRC_DIR))
FRAMEWORK_TOOLS_DIR := $(abspath $(FRAMEWORK_TOOLS_DIR))
FRAMEWORK_ASSET_GENERATOR := $(abspath $(FRAMEWORK_ASSET_GENERATOR))
EXAMPLE_SRC_DIR := $(abspath $(EXAMPLE_SRC_DIR))
EXAMPLE_RES_DIR := $(abspath $(EXAMPLE_RES_DIR))
EXAMPLE_INCLUDE_DIRS := $(foreach dir,$(EXAMPLE_INCLUDE_DIRS),$(abspath $(dir)))
BUILD_DIR := $(abspath $(BUILD_DIR))
FRAMEWORK_OBJ_DIR := $(abspath $(FRAMEWORK_OBJ_DIR))
EXAMPLE_OBJ_DIR := $(abspath $(EXAMPLE_OBJ_DIR))
ASSET_OBJ_DIR := $(abspath $(ASSET_OBJ_DIR))
ROM := $(abspath $(ROM))
OUTSIDE_DERIVED_PATHS := $(filter-out $(FRAMEWORK_ROOT)/%,$(FRAMEWORK_INCLUDE_DIR) $(FRAMEWORK_SRC_DIR) $(FRAMEWORK_TOOLS_DIR)) \
                         $(filter-out $(FRAMEWORK_TOOLS_DIR)/%,$(FRAMEWORK_ASSET_GENERATOR)) \
                         $(filter-out $(EXAMPLE_ROOT)/%,$(EXAMPLE_SRC_DIR) $(EXAMPLE_RES_DIR) $(BUILD_DIR)) \
                         $(filter-out $(BUILD_DIR)/%,$(FRAMEWORK_OBJ_DIR) $(EXAMPLE_OBJ_DIR) $(ASSET_OBJ_DIR) $(ROM))
ifneq ($(strip $(OUTSIDE_DERIVED_PATHS)),)
$(error Derived paths outside their owned roots: $(strip $(OUTSIDE_DERIVED_PATHS)))
endif
OUTSIDE_INCLUDE_DIRS := $(filter-out $(EXAMPLE_ROOT)/% $(FRAMEWORK_ROOT)/%,$(EXAMPLE_INCLUDE_DIRS))
ifneq ($(strip $(OUTSIDE_INCLUDE_DIRS)),)
$(error Include directories outside framework/example roots: $(strip $(OUTSIDE_INCLUDE_DIRS)))
endif
FRAMEWORK_SRCS := $(foreach src,$(FRAMEWORK_SRCS),$(abspath $(src)))
EXAMPLE_SRCS := $(foreach src,$(EXAMPLE_SRCS),$(abspath $(src)))
EXAMPLE_RES_SRCS := $(foreach src,$(EXAMPLE_RES_SRCS),$(abspath $(src)))

OUTSIDE_INPUTS := $(filter-out $(FRAMEWORK_SRC_DIR)/%,$(FRAMEWORK_SRCS)) \
                  $(filter-out $(EXAMPLE_SRC_DIR)/%,$(EXAMPLE_SRCS)) \
                  $(filter-out $(EXAMPLE_RES_DIR)/%,$(EXAMPLE_RES_SRCS))
ifneq ($(strip $(OUTSIDE_INPUTS)),)
$(error Source inputs outside their owned roots: $(strip $(OUTSIDE_INPUTS)))
endif

FRAMEWORK_OBJS := $(patsubst $(FRAMEWORK_SRC_DIR)/%.c,$(FRAMEWORK_OBJ_DIR)/%.o,$(FRAMEWORK_SRCS))
EXAMPLE_OBJS   := $(patsubst $(EXAMPLE_SRC_DIR)/%.c,$(EXAMPLE_OBJ_DIR)/%.o,$(EXAMPLE_SRCS))
ASSET_OBJS     := $(patsubst $(EXAMPLE_RES_DIR)/%.c,$(ASSET_OBJ_DIR)/%.o,$(EXAMPLE_RES_SRCS))
ALL_OBJS       := $(FRAMEWORK_OBJS) $(EXAMPLE_OBJS) $(ASSET_OBJS)
UNMAPPED_OBJECTS := $(filter-out %.o,$(ALL_OBJS))
OUTSIDE_OBJECTS := $(filter-out $(FRAMEWORK_OBJ_DIR)/%.o $(EXAMPLE_OBJ_DIR)/%.o $(ASSET_OBJ_DIR)/%.o,$(ALL_OBJS))
ifneq ($(strip $(UNMAPPED_OBJECTS) $(OUTSIDE_OBJECTS)),)
$(error Unmapped or outside object paths: $(strip $(UNMAPPED_OBJECTS)) $(strip $(OUTSIDE_OBJECTS)))
endif
DUPLICATE_OBJS := $(strip $(foreach o,$(sort $(ALL_OBJS)),$(if $(word 2,$(filter $(o),$(ALL_OBJS))),$(o))))

ifneq ($(DUPLICATE_OBJS),)
$(error Duplicate object paths: $(DUPLICATE_OBJS))
endif
```

Quickstart supplies `-Wl-yt0x1B -Wm-yc`; minimal supplies its own configuration, proposed as `-Wl-yt0x19 -Wm-yc` (MBC5 without Quickstart's RAM/battery requirement), to be verified during implementation. Task 6 includes negative duplicate-input, relative-list, empty-required-path, empty/late-definition, post-include-assignment, outside-root, `..`/symlink-escape, unsafe-basename, relative generator/ROM, traversal `EXAMPLE_NAME`, derived-path containment, and object-containment/totality tests for these checks, with a fixture for every required empty path variable.

Preserve public tool overrides `GBDK_HOME`, `LCC`, `PNG2ASSET`, `ROMUSAGE`, `PYTHON`, `EMULICIOUS_HOME`, and `EMULICIOUS`, and clear/export `INCLUDE`, `LIB`, and `CPATH` as the current Makefile does.

The root `Makefile` will only delegate `all`, `generate`, `convert`, `run`, `romusage`, `clean`, `clean-generated`, and `clean-all` to `examples/quickstart`. `framework.mk` will provide common targets from the example inputs; Quickstart alone will add legacy `convert`.

### 3. Generator CLI and output contract

All generators will require an explicit asset root:

```bash
python3 tools/generate_assets.py --assets-root examples/quickstart/res
python3 tools/gen_background.py --assets-root examples/quickstart/res [definition.py ...]
python3 tools/gen_font.py --assets-root examples/quickstart/res [definition.py ...]
python3 tools/gen_sprite.py --assets-root examples/quickstart/res [definition.py ...]
```

- Discovery occurs only under `<assets-root>/backgrounds`, `<assets-root>/fonts`, and `<assets-root>/sprites`; every output goes only to `<assets-root>`.
- An **individual** generator fails nonzero when its requested category is missing or empty. The **master** skips absent/empty categories but fails when the aggregate definition count is zero, allowing minimal to have backgrounds/fonts without sprites. Each example's `generate` target then verifies every basename in `EXAMPLE_GENERATED_ASSETS` has C, H, and PNG outputs, so a missing expected category or partial generation still fails. A wrong root therefore cannot produce a successful no-op.
- Definition-controlled `NAME` must match `^[A-Za-z_][A-Za-z0-9_]*$`. A shared builder helper will reject separators, absolute paths, `..`, and invalid C identifiers, and verify resolved C/H/PNG output paths remain contained under the resolved asset root. External definition files are allowed, but their output cannot escape the root. Tests include `../escape`, absolute names, separators, and external definitions.
- The master generator will pass explicit arguments to generator functions rather than sharing accidental global `sys.argv` state.
- Generated comment identifiers remain `tools/gen_*.py`; output-path printouts may change, but generated C/H data should remain byte-identical. PNG comparison uses decoded pixels, not binary file equality.

### 4. Minimal example

`examples/minimal/` will contain its own `Makefile`, `src/main.c`, example-owned state and registry, asset definitions, generated C/H, and PNG previews. It will display a static screen identifying itself and use only framework interfaces. Its exact text and palette may be selected during implementation, as spec 008 permits. It must not include Quickstart source, states, sprites, score, timer, lives, or asset definitions.

## Areas Touched

- `include/` and `src/` — relocated generic headers/implementations and the new registry API.
- `framework.mk`, root `Makefile`, and example Makefiles — shared rules, example-owned inputs, and root aliases.
- `examples/quickstart/` — relocated game, registry, definitions, generated assets, and legacy `convert`.
- `examples/minimal/` — new independent consumer and generated assets.
- `tools/` and `tests/host/` — example-root generator CLIs, dependency checks, state tests, and generator tests.
- `README.md`, `CONTRIBUTING.md`, `AGENTS.md`, `docs/`, `.vscode/`, `.github/PULL_REQUEST_TEMPLATE.md`, and `specs/_templates/` — path/command migration without altering managed Codefence blocks.
- `specs/features/008-framework-example-separation/` — this plan and tasks; mutable validation evidence remains in an external `SPEC008_EVIDENCE_DIR` until task 16 copies reviewed results into the spec. `specs/STATUS.md` and spec 009 links change only when status requires them.

## Implementation Steps

1. **Establish the pre-move evidence gate.** Commit the validation helpers and their host tests, verify a clean HEAD, and record its commit/tree plus the baseline commit/tree separately. Archive the exact baseline **tree ID** into a disposable export, verify its file list against `git ls-tree`, and record a clean build, ROM usage, linker/bank maps, export file list, and Quickstart emulator transitions with per-scenario results. Add `tests/host/force_banks.py` solely for disposable exports; it must refuse any checkout containing `.git`. Use the atomic PID-recording Emulicious wrapper with fresh PID files and cleanup traps. `validate_emulator_checklist.py` treats checklists/approvals as data and requires exact, unique, fully populated rows; `asset_manifest.py` parses only the two expected assignments as data, never sources them, and enforces canonical export/root containment before every expected-output deletion or assertion. For the pre-move layout it replaces `#pragma bank 255` with temporary fixed assignments: state title/gameplay/gameover/win -> banks 1/2/3/4 and `bg_title`/`bg_gameplay`/`bg_gameover`/`bg_win`/`font` -> banks 5/6/7/8/9. The post-move layout applies the same assignments under `examples/quickstart/src/states/` and `examples/quickstart/res/`. Player/enemy files without a pragma remain unchanged. These fixed banks exist only in disposable validation exports and are never delivered. Capture maps, ROM logs, export file lists, and emulator evidence with the process ID used for cleanup. The gate records `pre-move-gate.txt`; both task 2 blocks overwrite any old decision with `NO-GO` immediately after evidence canonicalization and before every tool, temp-root, or checkpoint check, and unsuccessful emulator cleanup overwrites it again. Success writes exactly `GO <clean-HEAD-commit> <clean-HEAD-tree>` only after every mandatory scenario has one exact `PASS` row with evidence, cleanup succeeds, and the checkout is still clean at that commit/tree. Task 3 rejects repository-local evidence or a dirty/changed checkpoint and requires that exact bound `GO` line. Any build, coverage, emulator, raw-access, duplicate/unexpected/malformed result, missing result/evidence, stale checkpoint, or cleanup failure therefore cannot reuse an older `GO`; it stops affected migration for a separate bug/spec and scope decision. Do not silently redesign banking.
2. **Relocate and decouple the framework.** Move generic headers/implementations to root `include/` and `src/`; remove Quickstart IDs, descriptor externs, includes, and registry from framework files; implement the registry API and host state tests.
3. **Move Quickstart.** Relocate game code and all seven definitions plus 21 generated C/H/PNG files into `examples/quickstart/`; add its example-owned registry and call `state_machine_init()` before the existing initial switch. Preserve source roles and conditional asset banking.
4. **Refactor generators.** Implement `--assets-root`, explicit master-generator arguments, aggregate-versus-category empty semantics, expected-output verification, and centralized safe-basename/resolved-path containment in `tools/gbc_asset_builder.py`. Add host tests for missing/empty roots, minimal's empty sprite category, malicious names, external definitions, and output isolation before relying on generation.
5. **Extract the build system.** Add `framework.mk`, Quickstart and minimal Makefiles, separate object namespaces, and root-only delegation. Build Quickstart directly from checked-in C/H before any generation.
6. **Add minimal.** Create its independent source, state/registry, definitions, generated outputs, and cartridge configuration. Prove minimal builds with Quickstart absent and Quickstart builds with minimal absent.
7. **Update documentation and configuration.** Migrate all paths/commands listed in `tasks.md`, preserve managed Codefence content and FixBrief files, update Codefence's documented scan paths to include `examples`, and pin historical baseline evidence to baseline SHA `01086b532598ac0709568366ad8b0cc46d449956` or label it pre-move.
8. **Validate and close only with evidence.** Run host tests, fresh-export direct builds, generation comparisons, every target in the spec matrix, ROM/map review, emulator scenarios, and available hardware checks. Update spec evidence/checklist/status only after the required results exist.

## Compatibility and Hardware Risks

| Risk | Mitigation |
|---|---|
| Raw autobanked descriptor/callback pointers may be invalid; current runtime behavior is unverified. | Mandatory pre-move map/emulator gate using `tests/host/force_banks.py` in disposable exports, then equivalent post-move transitions. Fixed banks are test-only. Stop for a separate spec if failed; no hidden trampoline redesign. |
| Const asset, collision-map, and string pointers carry no bank metadata. | Audit every access and bank map; preserve background/font autobanking and Quickstart player/enemy `USE_AUTOBANK=False`; validate actual rendering/collision, not just linking. |
| Object basename collisions after flattening paths. | Preserve relative subdirectories in all three object mappings and fail at parse time on duplicate output paths; include a negative build test. |
| Generator writes to the wrong root, escapes through `NAME`, or reports a successful no-op. | Required `--assets-root`, safe C-identifier basenames, resolved-path containment, aggregate/category empty semantics, expected-output assertions, and isolation tests. |
| `clean-generated` deletes checked-in inputs needed by direct builds. | Run direct-build checks first; exercise cleaning only in fresh disposable exports. |
| Generated files drift during relocation. | Compare Quickstart C/H byte-for-byte and PNG decoded content; document any path-only comment difference separately. |
| Root aliases or legacy `convert` accidentally change meaning. | Test every alias; root Makefile only delegates. Inspect `convert` paths statically and never claim it passed. |
| `make run` returns before emulator validation is complete. | Use fresh PID files, atomic wrapper publication, readiness waits, manual scenario results, `set -m` process-group supervision, EXIT/ERR traps, SIGTERM/SIGKILL escalation, bounded reaping, propagated cleanup failures, and verified process removal before cleaning. |
| Recent Codefence/FixBrief content is overwritten or weakened. | Preserve managed markers, separate C/header warning, workflow settings, and inline pricing synchronization. Codefence scans are not C validation. |
| Historical baseline links break or imply new behavior. | Pin evidence to baseline SHA `01086b532598ac0709568366ad8b0cc46d449956` or label it pre-move. |

## Validation Helpers

The task sequence creates small, testable helpers rather than relying on interactive shell state:

- `tests/host/export_tree.sh <tree-id> <empty-destination> [pathspec ...]` verifies the tree ID and an empty destination outside the checkout and evidence directory. Callers validate `SPEC008_TEMP_ROOT` before creating that destination; the helper revalidates canonical destination/archive parents before its own explicit-template archive creation, extracts without a pipeline, and compares the extracted file list with the selected Git tree entries.
- `tests/host/force_banks.py --export <disposable-export> --layout pre-move|post-move` applies only the documented temporary bank mappings. It canonicalizes the export and invoking checkout, refuses an export at or below that checkout or containing `.git`, and never modifies the working tree.
- `tests/host/validate_emulator_checklist.py` parses checklist and approval files as UTF-8 data. It matches scenario names literally, requires exactly one anchored result row per expected scenario with nonblank evidence, rejects duplicate/unexpected/malformed rows and every `FAIL`, mandates `PASS` for pre-move/post-fixed, and permits other `UNRUN` rows only with one complete maintainer/valid-date/rationale approval. Malformed or duplicate approval rows fail closed.
- `tests/host/asset_manifest.py` validates exactly the two expected single-line asset assignments as data, never executing the manifest. Its `remove` and `assert` operations require nonempty unique C-identifier basename lists, canonical roots contained by their exports, and direct-child C/H/PNG targets after symlink resolution; deletion uses Python file operations and absence checks include broken symlinks.
- Task 2 host tests exercise the actual gate shell paths with older-checkpoint and same-checkpoint stale `GO` fixtures, failed build/emulator reruns and cleanup, dirty/changed checkouts, and repository-local evidence. Task 3 entry must accept only the exact current clean commit/tree-bound `GO`; shared gate operations may be factored into an additionally tested helper.
- `tests/host/compare_generated.py --baseline <commit-id>` runs from the Git repository and reads the independent pre-move baseline through Git; its other arguments are generated Quickstart, root-alias, pristine minimal-reference, and generated minimal paths. It compares C/H bytes and decoded PNG pixels, never the mutable forced-bank export as a pristine reference.
- `tests/host/validate_cleaning.sh --tree-id <id> --evidence <dir> --manifest <examples.env>` rejects an in-checkout evidence directory, validates `SPEC008_TEMP_ROOT` before any creation and uses explicit templates there, creates independent exports for every cleaning surface/target, and records assertions and recovery logs. It never sources the manifest; all expected-output parsing, removal, and assertion goes through `asset_manifest.py` with the same containment rules and hostile fixtures.
- `tests/host/emulicious-wrapper.sh` atomically records its PID in a fresh `EMULICIOUS_PID_FILE` and then `exec`s Emulicious. Each interactive scenario removes stale temporary files, waits for PID readiness, enables `set -m`, and supervises the background launch by its process-group ID. EXIT/ERR cleanup uses the same 15-second deadline, signals the group even without a published PID, escalates to SIGKILL after a 15-second SIGTERM timeout, verifies group removal, reaps direct children with a bounded five-second wait, and propagates every cleanup failure as nonzero; stable PID copies are evidence only.

## Validation

Mutable logs, checklists, PID files, and tree-ID files stay in an external `SPEC008_EVIDENCE_DIR`, never in the checkout during validation. A separate canonical `SPEC008_TEMP_ROOT` is validated before any export/archive `mktemp`, and all such creations use explicit `$temp_root/...` templates rather than ambient `TMPDIR`; export and cleaning helpers enforce the same precreation rule. Every `python3 -m unittest` invocation also receives `TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root"` after those guards. Task 8 reruns the consolidated host block with a nonexistent repository-local ambient `TMPDIR`; explicit path/symlink absence assertions plus the clean-checkpoint command prove that no Python fixture created repository-local files, and an empty-directory mutation run proves the checkpoint cannot miss an empty untracked directory. Task 8 records the active `tree-id.txt` at a clean committed checkpoint; tasks 9–14 consume it. Task 15 records `final-tree-id.txt` and copies that exact ID over the active file before final reruns, so no later task recomputes `HEAD` after evidence writes. Task 16 alone copies reviewed evidence into the spec as a metadata-only change and retargets all paths if the spec moves.

Exact ordered commands and evidence files are assigned in [`tasks.md`](tasks.md). Required gates include:

- [ ] Pre-move build/map/emulator evidence establishes whether the existing banking pattern is valid.
- [ ] Host state tests pass, including negative/out-of-range IDs, NULL callbacks, cleanup/init order, and same-state restart. Every executable is built in a unique directory under the validated temp root and removed on exit:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set an external evidence directory}"
  : "${SPEC008_TEMP_ROOT:?Set an external temporary directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*) echo 'Evidence must be external' >&2; exit 1 ;;
  esac
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'Temporary root must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  test_dir=$(mktemp -d "$temp_root/state-machine-test.XXXXXX")
  trap 'rm -rf "$test_dir"' EXIT
  cc -std=c89 -Wall -Wextra -pedantic -Iinclude \
    tests/host/state_machine_test.c src/state_machine.c \
    -o "$test_dir/state-machine-test"
  "$test_dir/state-machine-test"
  TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
  ```

- [ ] Framework dependency checks reject example includes, symbols, asset names, and `examples/` paths in root `include/`, `src/`, and `framework.mk`. Comment-aware checks for `tools/` separately reject Quickstart-specific asset lists and hardcoded root-`res` output without banning generic example CLI documentation.
- [ ] Quickstart-only, minimal-only, and root-alias fresh exports build directly from checked-in C/H before generation. Example form:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  # Run only at a clean checkpoint after task 8 records the active tree.
  test -z "$(git status --porcelain --untracked-files=all)"
  : "${SPEC008_EVIDENCE_DIR:?Set an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*) echo 'Evidence must be external' >&2; exit 1 ;;
  esac
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  tree_id=$(cat "$evidence/tree-id.txt")
  test "$(git cat-file -t "$tree_id")" = tree
  q=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$q" \
    framework.mk include src examples/quickstart
  test ! -e "$q/tools"                 # Any generate dependency must fail.
  test ! -e "$q/examples/minimal"
  make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" clean all
  make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" romusage \
    > "$evidence/fresh-quickstart-romusage.txt"
  test -f "$q/examples/quickstart/obj/quickstart.gbc"
  test -z "$(git status --porcelain --untracked-files=all)"
  ```

- [ ] Comparative generation and every cleaning-target validation run only in disposable exports; the explicitly limited task 6/7 working-checkout smoke exceptions are not validation evidence. Before every regeneration, `asset_manifest.py remove` explicitly removes expected C/H/PNG outputs under canonical containment and proves absence, then `asset_manifest.py assert` proves recreation; pristine comparison references are never modified and the manifest is never sourced. Quickstart C/H and decoded PNG content are compared, and neither root `res/` nor the other example is written.
- [ ] Every `all`, `generate`, `run`, `romusage`, `clean`, `clean-generated`, and `clean-all` row in spec 008 is exercised or has a recorded limitation. `convert` is inspected only.
- [ ] ROM usage is reviewed against historical ROM_0 3,771 bytes and ROM_1 10,924 bytes without requiring identical banking; unexpected growth is investigated.
- [ ] Quickstart title/START/movement/jumping/pit/enemy/HUD/win/game-over and minimal static-screen/frame-loop scenarios pass in Emulicious when available. Duplicate, unexpected, or malformed rows and blank evidence block; `FAIL` always blocks; `UNRUN` requires exactly one complete `APPROVED` limitation with maintainer, real ISO calendar date, and rationale, and every forced-bank row must be `PASS` with evidence. Physical CGB hardware is tested when accessible; every unrun surface is recorded.
- [ ] Codefence supported-file/dependency scans and FixBrief review are run where applicable, with their limitations recorded. No C/header coverage is claimed from Codefence 0.3.0.

Local tool paths for the current workstation are `GBDK_HOME=/Users/klee/.local/share/gbdk` and `EMULICIOUS_HOME=/Users/klee/.local/share/emulicious`. Commands in tasks use the environment variables so fresh exports remain portable.

## Approval and Status Gates

- Approval was recorded on 2027-01-01: the `int16_t` state API, build variables/object mappings, generator contract, and banking gate are approved. The spec, plan, and tasks are `planned`; implementation has not started.
- Mark `in-progress` only when implementation starts. Task 2 must record a go decision at the pre-move evidence gate before task 3 begins source migration.
- Move spec 008 to `specs/complete/` only after every acceptance criterion has evidence. At that point update `specs/STATUS.md`, preserve next ID **010**, and retarget spec 009's spec 008 links. Do not mark spec 009 implemented as part of this work.
- Declare an exact code-freeze commit/tree for the final full matrix and independent review, stored externally and propagated to the active tree-ID file before reruns. Subsequent reviewed-evidence/status metadata edits require a fresh link/frontmatter/STATUS/evidence-path review; any source, build, generator, test, or narrative documentation content change returns to the full matrix instead of relying on the earlier result.
