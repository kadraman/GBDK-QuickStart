---
title: "Reusable SFX Library"
id: 9
slug: "reusable-sfx-library"
status: draft
origin: original
baseline: ""
authors: ["@kadraman"]
created: "2026-12-31"
updated: "2026-12-31"
issue: "https://github.com/kadraman/GBDK-QuickStart/issues/12"
area: audio
---

# Feature Specification: Reusable SFX Library

Status values: `draft` | `specified` | `planned` | `in-progress` | `complete` | `superseded` | `wont-do`. See [the spec process](../../README.md#status-lifecycle).

## Summary

Define a reusable sound-effects runtime for GBDK-2020 4.6.0 using C89-style syntax with GBDK extensions, static channel slots, single-channel scripted definitions, priorities, and music-channel reservations. Add an independent `examples/sfx_quickstart/` consumer using [spec 008](../008-framework-example-separation/spec.md)’s proposed layout and a pinned hUGEDriver music demonstration. No SFX implementation exists; this draft replaces the former Copilot prompt rather than reconstructing completed behavior.

## Problem Statement

The repository has no reusable audio API or SFX runtime. The former `docs/sound-effects-lib.md` was a Copilot instruction prompt, not an implementation or complete specification. It delegated the exact header to an unavailable external “Page,” mixed prompts with requirements, and left timing, validation, ownership, and testing ambiguous.

Raw APU offsets made channel fallback unsafe because CH1 and CH2 scripts are not interchangeable. The prompt’s example could also clear a reservation while hUGEDriver continued using the channel. Its root `include/` and `src/` directories resemble spec 008’s reusable root, but its example `main.c` location, root Makefile, and `build/*.gb` output conflict with spec 008’s example-owned Makefiles, `framework.mk`, and example-local `obj/*.gbc` outputs. The current repository additionally uses `src/lib/`.

## Requirements

### Scope and Layout

- Implementation MUST target spec 008’s root `include/`, `src/`, `framework.mk`, generic `tools/`, and independent `examples/` layout. It MUST follow the implementation produced by spec 008 or include that migration in the same approved plan; it MUST NOT create a competing layout under the current `src/lib/` tree.
- Root `include/sfx.h` MUST contain the self-contained public API. Root `src/sfx.c` MUST contain the runtime and root `src/sfx_defs.c` the preset families. Private declarations MAY be placed in private headers under `src/`.
- Framework files MUST NOT depend on example code, hUGEDriver, a song, or paths under `examples/`.
- `examples/sfx_quickstart/` MUST own its `Makefile`, `src/main.c`, driver dependency, exported song data, and example-specific definitions. Its ROM MUST be `examples/sfx_quickstart/obj/sfx_quickstart.gbc`.
- Implementation MUST add `docs/sfx.md`. The former `docs/sound-effects-lib.md` was deleted by this spec change and MUST NOT remain as a second authority; its historical revision remains linked in References.

### Language, Storage, and API Stability

- Project-owned C sources MUST use C89-style syntax with GBDK extensions and `<stdint.h>`, with no dynamic allocation, host APIs, or C99-only constructs. This rule does not apply to vendored assembly or unmodified third-party driver and tracker-exported C/header files; those files MUST have separately documented tool requirements and remain subject to build and compatibility validation. Slots and scratch storage MUST be static; scripted data MUST be `const`.
- The public header below is the authoritative initial API, including its C++ guards. Changes to names, signatures, enum values, fields, or semantics REQUIRE a spec update and migration notes.
- Custom definitions, frames, and operation arrays MUST be static `const` objects in nonbanked Bank-0 storage for the entire program lifetime. Stack, heap, mutable, banked, or reclaimable definitions are outside the initial API contract. The runtime cannot verify these caller preconditions and MUST NOT claim to do so.
- Structural validation MUST be distinguished from those caller preconditions. The runtime MUST validate non-NULL pointers, counts, enum ranges, channel/register rules, and script ordering, but it MUST NOT claim to prove array bounds, storage duration, const placement, or ROM-bank residency.
- Initial runtime functions and every preset array MUST be verified as nonbanked Bank-0 entries in the linker map; `const` alone is not evidence of placement. Banked custom definitions REQUIRE a separate bank-aware handle and switch/restore design.

### Initialization, Ownership, and Masking

- `sfx_init()` MUST initialize all slots to IDLE and `music_mask` to `0x00`. It MUST NOT write APU registers, wave RAM, or hUGEDriver state.
- The runtime MUST maintain four static slots in CH1, CH2, CH3, CH4 order. CH3 MUST remain IDLE in this version.
- `music_mask` is an allocator avoid-list only; any example shadow copy is caller-maintained. Setting a bit MUST NOT itself mute, claim, or reroute hardware. Ownership of an active SFX slot is independent of later mask changes.
- `sfx_set_music_mask()` MUST synchronously store `mask & SFX_CHANNEL_MASK` before returning, ignore the upper four bits, and affect subsequent allocation only; every later allocation call MUST use that stored value. It MUST NOT write APU registers or change slot/pending state. Active slots MUST be allowed to finish, and mask changes alone MUST NOT cancel an already pending start.
- `sfx_stop_all()` MUST cancel pending playback and queue silence for every non-IDLE SFX-owned slot, even if its channel was added to `music_mask` after playback started. It MUST NOT touch channels with no SFX-owned slot, global APU registers, or hUGEDriver state.

### Definition and Script Validation

- `sfx_play()` MUST reject IDs outside `0 .. SFX_ID_COUNT-1`. Every play call MUST reject priority arguments outside DEFAULT, LOW, NORMAL, and HIGH before changing slot state. `sfx_play_def()` MUST reject NULL and invalid definitions. Success returns `1`; failure returns `0`. Every failure return, whether caused by an invalid ID, priority, definition, preset family, or no eligible candidate, MUST leave slots, `music_mask`, pending playback, and APU state unchanged; all validation MUST complete before any scheduling change.
- A definition MUST specify exactly one channel: CH1, CH2, or CH4. CH3 and multi-channel masks are invalid for custom definitions in this version.
- `priority_hint` MUST be LOW, NORMAL, or HIGH. DEFAULT resolves through this hint; LOW, NORMAL, and HIGH have increasing numeric priority.
- Definitions MUST contain 2–32 frames; one-frame definitions, including triggered one-frame definitions, MUST be rejected. Every frame MUST have `vbls` in 1–255, `count` in 1–8, and non-NULL `ops` and `frames` pointers as applicable.
- Each symbolic register MUST NOT appear more than once per frame. Retiggers or repeated writes MUST use later frames. This removes ambiguous last-write-wins behavior, including duplicate NR43 writes.
- Reserved bits MUST be rejected: NR10 `val & 0x80`; NR14/NR24 `val & 0x38`; NR44 `val & 0x3f`; and NR41 `val & 0xc0`. Other register values are valid only for the definition’s single channel as shown below.
- Every definition MUST contain at least one `SFX_REG_FREQ_HIGH` operation with bit 7 set; a definition without a trigger MUST be rejected. The first such operation is the first trigger. CH1 scripts MUST write SWEEP, LENGTH_DUTY, ENVELOPE, and FREQ_LOW before that trigger; CH2 scripts MUST write LENGTH_DUTY, ENVELOPE, and FREQ_LOW before it; CH4 scripts MUST write LENGTH_DUTY, ENVELOPE, and NOISE_POLY before it. Setup and trigger MAY share a frame only when setup operations appear earlier in the array. Later retriggers within the same definition MAY reuse earlier setup.
- These setup writes are mandatory for every new definition, including immediate reuse after natural completion, stop, or preemption. DAC disable MUST NOT be treated as clearing persistent channel state: a new CH1 definition MUST explicitly write SWEEP (zero when sweep is unused), and a new CH4 definition MUST explicitly write LENGTH_DUTY before its first trigger. This full-setup rule avoids relying on an assumed hardware reset; reuse safety MUST be verified with the prior-state tests below.
- The final frame MUST contain exactly one operation: `SFX_REG_ENVELOPE` with value `0x00`, disabling the channel DAC. Extra operations in the final frame MUST be rejected. Earlier frames MAY implement envelope or length tails. Natural completion therefore leaves no untracked SFX-owned audible tail and permits immediate slot reuse subject to the full-setup rule above.

### Symbolic Register Operations

Public scripts MUST use symbolic operations rather than raw APU offsets. Each definition is valid only for its single declared channel; preset variants are separate definitions and MUST be validated and auditioned separately.

| Symbol | CH1 offset | CH2 offset | CH4 offset | Channel rule |
|---|---:|---:|---:|---|
| `SFX_REG_SWEEP` | `0x10` | — | — | CH1 only; mandatory before first trigger; bit 7 must be zero |
| `SFX_REG_LENGTH_DUTY` | `0x11` | `0x16` | `0x20` | Mandatory before first trigger; CH4 bits 6–7 must be zero |
| `SFX_REG_ENVELOPE` | `0x12` | `0x17` | `0x21` | CH1, CH2, and CH4 |
| `SFX_REG_FREQ_LOW` | `0x13` | `0x18` | — | CH1 and CH2 only |
| `SFX_REG_FREQ_HIGH` | `0x14` | `0x19` | `0x23` | CH1/CH2 bits 3–5 and CH4 bits 0–5 must be zero |
| `SFX_REG_NOISE_POLY` | — | — | `0x22` | CH4 only; sole scripted NR43 operation |

The runtime MUST map operations for the definition’s declared channel and write script values verbatim. It MUST NOT implicitly set trigger bits or substitute one channel’s register semantics for another’s. Unused offsets `0x15` and `0x1F`, CH3 registers, wave RAM, NR50, NR51, and NR52 MUST NOT be script-writable.

### Playback, Preemption, and Timing

- `sfx_play_def()` MUST consider only the definition’s declared channel. `sfx_play()` MUST try the selected preset family’s channel-specific variants in CH1, CH2, CH4 order, skipping missing variants, CH3, and channels in `music_mask`.
- For each candidate, an IDLE slot is eligible. A PLAYING slot is eligible only when the new effective priority is strictly higher; equal priority is not eligible. A STOPPING slot is not eligible. Eligibility is re-evaluated by later play calls only after an update transitions that slot to IDLE or PLAYING.
- The first eligible candidate MUST be selected. Preemption of a lower-priority PLAYING slot is mandatory in that case. If no candidate is eligible, the call MUST fail with the atomicity guarantee above.
- All SFX-owned runtime APU writes, including script, preemption, and stop/silence writes, MUST occur inside `sfx_update()` during the integration’s VBlank interval. Integration-owned initialization writes and hUGEDriver writes are separate from this SFX-runtime rule and follow the ordering below. `sfx_play()` and `sfx_stop_all()` only validate and schedule state; they MUST NOT write registers immediately.
- `sfx_init()` MUST be called before the main loop. `sfx_play()`, `sfx_play_def()`, `sfx_stop_all()`, `sfx_set_music_mask()`, and `sfx_is_busy()` MUST be called only between updates in main-loop context, never from inside `sfx_update()` or an interrupt handler. In the transition table, N is the next `sfx_update()` invocation after the call; a call earlier in the same VBlank but before that invocation uses that N. Calls during an update are prohibited rather than deferred.
- A successful play on an IDLE slot enters PLAYING with `frame_i = 0` and `wait = frames[0].vbls`.
- Every stop or preemption silence sequence MUST be exactly one `SFX_REG_ENVELOPE` write with value `0x00`, mapped to the old slot’s channel and emitted in one update.
- Preemption enters STOPPING with the old definition retained and the new definition pending. On the next update N, the runtime MUST emit the old DAC disable, cancel the old definition, and initialize the pending definition as PLAYING with `frame_i = 0` and `wait = frames[0].vbls`. It MUST NOT decrement that wait or apply a pending frame during N; normal PLAYING processing resumes on N+1.
- `sfx_stop_all()` MUST cancel every pending start at call time without APU writes and leave affected slots STOPPING. On their already-scheduled next update N, it MUST emit the old DAC disable and, with no pending definition remaining, transition them to IDLE at the end of N. Calling `sfx_stop_all()` on an already STOPPING slot MUST NOT restart or postpone its scheduled silence, and a canceled pending definition MUST NOT start afterward.
- On each update, a slot that was already PLAYING at the start of that update decrements positive `wait`. When `wait` reaches zero, it applies exactly one frame in array order, then loads the next frame’s `vbls` or becomes IDLE at the end of that update after the required final DAC-disable operation. For a newly scheduled or initialized definition, `vbls == 1` applies on the first eligible PLAYING update and `vbls == 2` on the second. A slot entering PLAYING from STOPPING during update N MUST NOT decrement or apply a frame during N.
- The exact transitions are:

| Request or state before update N | Required work during update N | State at end of N | First frame or reuse point |
|---|---|---|---|
| Play accepted on IDLE | Normal PLAYING processing | PLAYING | Frame 0 on N for `vbls == 1`, or N+1 for `vbls == 2` |
| Preemption of PLAYING | Emit old DAC disable; cancel old; initialize pending; do not decrement or apply pending | PLAYING with the pending definition active | Frame 0 on N+1 for `vbls == 1`, or N+2 for `vbls == 2` |
| Mask change before update N while active or pending | No additional APU write or cancellation attributable to the mask change; the setter already stored the mask synchronously; perform all work required by the existing state row, including that row’s APU writes and cancellation | No additional slot-state or pending-schedule change beyond the existing state row; existing N/N+1/N+2 timing preserved | Existing frame/reuse point unchanged; the stored mask affects only subsequent allocation |
| Final frame due on PLAYING | Apply the final single DAC-disable operation | IDLE | Reusable by a later play call after N |
| `sfx_stop_all()` on PLAYING | Emit old DAC disable; cancel old | IDLE | Reusable by a later play call after N |
| `sfx_stop_all()` on STOPPING | Any pending start was canceled by the call; emit the already-scheduled old DAC disable | IDLE | Reusable by a later play call after N |

- `sfx_is_busy()` MUST return `1` for PLAYING or STOPPING slots, including pending starts, and `0` only when all slots are IDLE. It is not a storage-reclamation signal; custom definitions have program lifetime.
- `sfx_update()` MUST be called exactly once per VBlank and MUST NOT busy-wait or call hUGEDriver.

### Presets

- Preset IDs MUST be JUMP, LASER, EXPLOSION, and UI_BLIP. JUMP, LASER, and EXPLOSION MUST have helper functions; UI_BLIP is available through `sfx_play()`.
- Private preset families MUST contain separate single-channel definitions: JUMP has CH1 and CH4 variants, LASER has CH2 and CH4 variants, EXPLOSION has only CH4, and UI_BLIP has CH2 and CH4 variants. Family lookup order is CH1, CH2, CH4, skipping absent variants.
- Every variant within a preset family MUST have the same `priority_hint`. DEFAULT MUST resolve once to that shared family hint before candidate fallback; a mixed-hint family is invalid and MUST be rejected before allocation or scheduling. The entire selected family MUST be validated before any candidate is scheduled.
- Every variant MUST have an independent operation stream valid for its channel and MUST be auditioned independently. No variant MAY reuse another channel’s raw register stream or assume identical timbre.
- Initial runtime and preset storage MUST remain in nonbanked Bank-0 storage and meet the approved memory budgets. Fixed bank numbers and silent autobanking are prohibited.

### hUGEDriver and Example Behavior

- The proposed driver source is pinned to `d6863d29472e1e2fa75e75c3c826cda7e70b0c8e`. Its pinned README states a public-domain dedication; implementation MUST still verify and record license and provenance before use. Its raw `hUGEDriver.asm` is RGBDS assembly; direct GBDK compatibility MUST NOT be assumed.
- Before this spec advances beyond draft, `plan.md` MUST document a working assembler/linker/object-format or conversion workflow, exact tool versions, song-export ABI and tracker version, or approve a GBDK-compatible driver port. A clean build without hUGETracker MUST be demonstrated. If this cannot be achieved, the hUGEDriver example is blocked and this spec MUST remain draft or be revised.
- Driver and song storage MUST initially be nonbanked Bank-0 storage verified in the linker map, or have an approved switch/restore design around every driver call. Autobanking alone MUST NOT be treated as pointer safety.
- Static review MUST cover every order stream, instrument, effect, and routine for CH4 and global-register use. Dynamic tests MUST record NR41–NR44 and NR50–NR52 writes during `hUGE_dosound()` while a CH4 SFX is active. The integration is acceptable only if CH4 behavior is documented inert and every NR50–NR52 write is explicitly identified and approved in `plan.md`; any unapproved write requires revision of the spec, song, driver, or mute policy. If CH4 muting is required, this spec MUST be revised or another song/driver selected.
- The selected song MUST have no CH4 orders or effects and MUST leave CH4 inert, rather than merely having no audible CH4 notes. Any song effect that writes global registers MUST be documented and approved under the preceding rule. The default hUGEDriver example song MUST NOT be assumed to qualify.
- The pinned README’s GBDK quick start assigns global sound enable to the integration. The example MUST make the following first three APU writes during initialization, in this exact order, before `hUGE_init()` and before any driver or SFX APU write:

| Order | Writer | Register | Value | Initialization count and ordering |
|---:|---|---|---:|---|
| 1 | Example integration | `NR52_REG` | `0x80` | Exactly once; must be the first APU write |
| 2 | Example integration | `NR51_REG` | `0xFF` | Exactly once; after NR52 |
| 3 | Example integration | `NR50_REG` | `0x77` | Exactly once; after NR51 |

After these writes, the example MUST call `hUGE_init()` and then `sfx_init()`. The approved hUGEDriver initialization path MUST NOT write NR52, NR51, or NR50 during initialization; if the selected driver or port does, the integration is blocked until a duplicate-free sequence is approved through a spec revision. These integration-owned writes are exempt from the SFX-only `sfx_update()` rule. The exactly-once rule applies to initialization only; later playback writes are governed separately by the global-write approval rule. The example MUST set an example-owned `uint8_t music_mask` to CH1 | CH2 | CH3 before calling `sfx_set_music_mask(music_mask)`.
- Each main-loop iteration MUST perform `wait_vbl_done()`, `hUGE_dosound()`, then `sfx_update()`, exactly once, without also registering either update function as an interrupt handler.
- Controls MUST be A = JUMP/NORMAL, B = EXPLOSION/HIGH, SELECT = LASER/LOW, and START = `music_mask ^= SFX_CH4; sfx_set_music_mask(music_mask);`. The shadow variable preserves CH1–CH3 and all other bits.
- With CH1–CH3 reserved, preset family fallback MUST select each family’s CH4 variant. Higher-priority effects MUST preempt lower-priority SFX on CH4 while music continues. When CH4 is reserved, new calls MUST fail and active effects MUST finish.
- The example MUST NOT clear CH1–CH3 reservations or call `hUGE_mute_channel()` unless a later spec revision explicitly approves a verified-unused-channel policy.

### Build and Documentation Surface

- The example MUST build with GBDK-2020 4.6.0; no older minimum is claimed. Project-owned C sources, vendored assembly, and any unmodified third-party driver or tracker-exported C/header files MUST have separately documented tool requirements.
- For DMG compatibility, the example MUST use lowercase `-Wm-yc`, not CGB-only `-Wm-yC`, and validation MUST verify header byte `0x143 == 0x80` and an actual DMG boot. If that cannot be achieved, the spec MUST be revised to CGB-only before implementation is marked planned.
- The example Makefile MUST use `framework.mk` and provide `all`, `romusage`, `run`, `clean`, `generate`, `clean-generated`, and `clean-all` targets. Every canonical command MUST be fully qualified with `make -C examples/sfx_quickstart`.
- After compatible driver objects and the exported song are actually checked in, `generate` and `clean-generated` MUST be documented no-ops that exit 0 and explain that regeneration requires the external tracker/toolchain. Until those inputs exist, their absence is an open implementation blocker, not a current fact. `clean-all` MUST remove build output only and MUST NOT delete the sole checked-in song or driver inputs.
- A fresh export containing only the framework and this example, with other examples and hUGETracker absent, MUST build directly before any generation step. This proves example independence and checked-in-input sufficiency.
- Before this spec advances beyond draft, `plan.md` MUST approve numeric ROM_0, ROM_1, WRAM, HRAM, stack, and worst-case cycle budgets, including validation, play, update, stop, and hUGEDriver paths. Normal update work is bounded by four slots and eight writes per slot; other paths require separate accounting.
- Implementation MUST add `docs/sfx.md` and update the documentation/configuration surfaces required by spec 008, including `README.md`, `AGENTS.md`, `CONTRIBUTING.md`, and `.vscode/` where applicable.

### Non-Goals

- CH3 wave-effect scripts, wave RAM loaders, and CGB full-volume CH3 unlocks.
- Global ducking or playback-time changes to NR50/NR51/NR52 by SFX scripts, stop/silence sequences, or the SFX runtime. hUGEDriver global writes are governed by the explicit approval rule above.
- Taking over hUGEDriver-owned channels or using `hUGE_mute_channel()` without a later approved policy.
- Dynamic or reclaimable custom definitions, fixed bank numbers, unapproved autobanking, new tracker/editor tooling, host APIs in ROM code, or an on-screen debug interface.

## Proposed Solution

### Behavior

Dependencies MUST point from the example to the framework, never in reverse:

```text
example Makefile -> framework.mk -> root include/ and src/
example song -> approved hUGEDriver workflow -> verified-inert CH4 / music on CH1-CH3
example SFX calls -> root SFX runtime -> CH4 while CH1-CH3 are reserved
```

Slot state is IDLE, PLAYING, or STOPPING. Play and stop requests schedule state; only `sfx_update()` emits SFX-owned runtime APU writes. Integration-owned initialization and hUGEDriver writes are separate and follow the required ordering. Natural completion and preemption both end with DAC disable before a slot becomes reusable.

### Player or Developer Surface

#### Public C API

```c
#ifndef SFX_H
#define SFX_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define SFX_MAX_FRAMES 32u
#define SFX_MAX_WRITES_PER_FRAME 8u
#define SFX_CHANNEL_MASK 0x0Fu

typedef enum {
    SFX_CH1 = 0x01,
    SFX_CH2 = 0x02,
    SFX_CH3 = 0x04,
    SFX_CH4 = 0x08
} sfx_channel_t;

typedef enum {
    SFX_PRIORITY_DEFAULT = 0,
    SFX_PRIORITY_LOW = 1,
    SFX_PRIORITY_NORMAL = 2,
    SFX_PRIORITY_HIGH = 3
} sfx_priority_t;

typedef enum {
    SFX_ID_JUMP = 0,
    SFX_ID_LASER,
    SFX_ID_EXPLOSION,
    SFX_ID_UI_BLIP,
    SFX_ID_COUNT
} sfx_id_t;

typedef enum {
    SFX_REG_SWEEP = 0,
    SFX_REG_LENGTH_DUTY,
    SFX_REG_ENVELOPE,
    SFX_REG_FREQ_LOW,
    SFX_REG_FREQ_HIGH,
    SFX_REG_NOISE_POLY
} sfx_reg_t;

typedef struct {
    uint8_t reg; /* sfx_reg_t value, not an APU offset */
    uint8_t val;
} sfx_write_t;

typedef struct {
    uint8_t vbls;
    const sfx_write_t *ops;
    uint8_t count;
} sfx_frame_t;

typedef struct {
    uint8_t channel; /* exactly SFX_CH1, SFX_CH2, or SFX_CH4 */
    uint8_t priority_hint;
    const sfx_frame_t *frames;
    uint8_t frame_count;
} sfx_def_t;

void sfx_init(void);
void sfx_update(void);
uint8_t sfx_play(sfx_id_t id, sfx_priority_t priority);
uint8_t sfx_play_def(const sfx_def_t *def, sfx_priority_t priority);
uint8_t sfx_is_busy(void);
void sfx_stop_all(void);
void sfx_set_music_mask(uint8_t mask);

uint8_t sfx_play_jump(sfx_priority_t priority);
uint8_t sfx_play_laser(sfx_priority_t priority);
uint8_t sfx_play_explosion(sfx_priority_t priority);

#ifdef __cplusplus
}
#endif

#endif
```

Private slot state and test declarations MUST NOT appear in this header. C++ guards preserve the original header’s inclusion compatibility; they do not imply that GBDK ROM sources are C++.

#### Mask Example

```c
static uint8_t music_mask;

sfx_init();
music_mask = SFX_CH1 | SFX_CH2 | SFX_CH3;
sfx_set_music_mask(music_mask);

/* START, on a newly pressed edge: */
music_mask ^= SFX_CH4;
sfx_set_music_mask(music_mask);
```

### Asset and Build Surface

```text
include/
└── sfx.h                         # Public API and scripted data types
src/
├── sfx.c                         # Validation, slots, timing, register mapping
├── sfx_defs.c                    # Nonbanked Bank-0 preset families
└── sfx_defs.h                    # Private preset lookup declaration (optional)
examples/sfx_quickstart/
├── Makefile
├── src/main.c
├── res/music/                    # Checked-in exported song and provenance
├── vendor/hUGEDriver/            # Approved driver source/objects and license
└── obj/sfx_quickstart.gbc        # Build output; not source
docs/
└── sfx.md                        # Added during implementation
tests/
└── sfx/                          # Host-side validation and register-trace tests
```

The exact driver object source, assembler/linker workflow, song ABI, and storage map are open blockers, not assumptions. Build outputs and generated song data MUST be distinguishable, and the default build MUST consume only checked-in inputs.

### Examples

| Input | Required result |
|---|---|
| A | JUMP at NORMAL priority |
| B | EXPLOSION at HIGH priority; preempts lower-priority SFX on CH4 |
| SELECT | LASER at LOW priority |
| START | Toggle only CH4 through the example-owned shadow mask |

A custom definition targets one channel and uses static Bank-0 storage for the program lifetime. This complete CH2 example sets up and triggers a blip in frame 0, then disables the DAC in frame 1:

```c
static const sfx_write_t blip_start_ops[] = {
    {SFX_REG_LENGTH_DUTY, 0x80},
    {SFX_REG_ENVELOPE, 0xF0},
    {SFX_REG_FREQ_LOW, 0x80},
    {SFX_REG_FREQ_HIGH, 0x80}
};

static const sfx_write_t blip_silence_ops[] = {
    {SFX_REG_ENVELOPE, 0x00}
};

static const sfx_frame_t blip_frames[] = {
    {1u, blip_start_ops, 4u},
    {1u, blip_silence_ops, 1u}
};

static const sfx_def_t blip_def = {
    SFX_CH2, SFX_PRIORITY_NORMAL, blip_frames, 2u
};
```

The example still requires explicit nonbanked Bank-0 placement verified in the linker map; `static const` alone does not establish placement. Its audible result MUST also be reviewed rather than inferred from the script.

Canonical build commands are:

```bash
make -C examples/sfx_quickstart clean all
make -C examples/sfx_quickstart romusage
make -C examples/sfx_quickstart run
make -C examples/sfx_quickstart clean
make -C examples/sfx_quickstart generate
make -C examples/sfx_quickstart clean-generated
make -C examples/sfx_quickstart clean-all
```

## Implementation Plan

### Areas Touched

- Root `include/` and `src/` for the API, runtime, and presets.
- `examples/sfx_quickstart/` for the example, song, approved driver workflow, and Makefile.
- `tests/sfx/` for host-side validation and register traces.
- `framework.mk` only if the implementation produced by spec 008 needs a documented SFX-specific hook.
- `docs/sfx.md`, `README.md`, `AGENTS.md`, `CONTRIBUTING.md`, `.vscode/` where applicable, and `specs/STATUS.md`.

### Step-by-Step Plan

1. Complete spec 008 or approve its migration in this plan. Confirm the example Makefile and public include pattern before adding SFX files.
2. Resolve the hUGEDriver assembler/linker/ABI and song-storage blockers, or revise the example approach through a spec update. Do not assume raw RGBDS assembly links with GBDK.
3. Freeze `include/sfx.h`, private preset declarations, and the host `SFX_TEST_MODE` interface. Approve numeric memory/cycle budgets and the exact host-test command before moving beyond draft.
4. Implement structural validation, symbolic mapping, slot states, allocation, priorities, mask handling, queued silence, and frame timing. Add host tests before presets.
5. Add independent per-channel preset variants and review their traces, reserved bits, trigger ordering, final DAC disable, listening results, and linker-map placement.
6. Statically and dynamically verify driver/song channel ownership. Add the example, checked-in inputs, Makefile targets, and `docs/sfx.md`.
7. Run fresh-export, target-build, ROM/RAM/HRAM/stack, emulator, and hardware validation. Update documentation and spec status only after the required evidence exists.

### Backward Compatibility

- This is a new API with no runtime users. The former prompt was deleted by this spec change; its historical Git revision remains linked for comparison.
- No implementation MAY use the current `src/lib/` layout as a shortcut. Integrations MUST follow the layout produced by spec 008.
- Custom definitions have static Bank-0 program lifetime. There is no completion-based reclamation API and no bank-switching promise.

### Hardware and Compatibility Considerations

- Global APU setup belongs to the integration. Script operations and stop sequences MUST NOT change global power or routing registers.
- VBlank write safety, reserved bits, trigger ordering, DAC-disable behavior, and audible clicks REQUIRE trace and listening validation.
- Initial scripts avoid CH3 and CGB-specific volume behavior. Lowercase `-Wm-yc`, header `0x143 == 0x80`, and DMG boot are required for the claimed compatibility.
- Initial runtime, presets, driver, and song storage require linker-map verification. Raw pointers carry no bank metadata and autobanking does not make them safe.
- HRAM and stack accounting MUST include hUGEDriver as well as SFX validation, play, update, preemption, and stop paths.

## Testing Strategy

### Automated Tests

Host-side tests MUST compile the runtime with `SFX_TEST_MODE` and record channel, mapped register offset, and value in a fixed-size ring buffer. Overflow MUST set an explicit failure flag. Tests MUST cover:

- Initialization defaults and absence of immediate SFX-owned or global APU writes from SFX initialization, play, and stop calls. Integration-owned initialization and hUGEDriver writes MUST be traced separately and checked against the approved sequence.
- An initialization trace proving NR52 = `0x80` is the first APU write, followed by NR51 = `0xFF` and NR50 = `0x77`, each exactly once before `hUGE_init()`, with no duplicate driver initialization writes. Later playback writes MUST be evaluated separately under the global-write approval rule.
- Unknown IDs, invalid priority arguments and hints, NULL pointers, count limits, zero `vbls`, invalid channels, reserved bits, duplicate operations, one-frame definitions, missing triggers, extra final-frame operations, missing or late setup before first trigger (including omitted or late CH1 SWEEP and CH4 LENGTH_DUTY), mixed-hint preset families, and missing final DAC disable.
- Exact-channel `sfx_play_def()` behavior and preset-family CH1 → CH2 → CH4 fallback, including missing variants, ineligible STOPPING slots, and mixed-hint family rejection before scheduling.
- Shared-family DEFAULT hints, lower/equal/higher priorities, mandatory preemption, atomicity for every failure class, and pending-start cancellation.
- Mask changes during active playback and while a start is pending, proving that mask changes alone do not cancel pending starts and that every later allocation uses the synchronously stored mask. Include active CH4 → reserve CH4 → `sfx_stop_all()` and overlaps with preemption, final-frame completion, and stop requests; existing transition timing MUST remain unchanged and ownership MUST be independent of the newer mask.
- The exact N, N+1, and N+2 transitions in the table above, including the allowed request boundary and a mask change before pending initialization that preserves the existing schedule; `vbls` 1, 2, and 255; one frame per update; operation order; queued old-silence/new-start ordering; final DAC disable; and immediate reuse after natural completion.
- Immediate reuse after nonzero prior CH1 sweep and CH4 length state, proving that each new definition emits its mandatory full setup before its first trigger rather than relying on DAC disable as a reset.
- Stop-after-completion, stop during STOPPING without restarting or postponing silence, ring-buffer overflow, host compilation, and a separate target compile using the exact GBDK flags.

### Emulator and Hardware Scenarios

- Build and launch the example; verify distinct per-channel preset variants and HIGH-priority preemption on CH4.
- Toggle START and verify failed new calls while CH4 is reserved, completion of active effects, and uninterrupted music.
- Dynamically record NR41–NR44 and NR50–NR52 during `hUGE_dosound()` with active CH4 SFX. Compare every global write with the approved `plan.md` inventory and investigate every unapproved write before accepting the integration.
- Verify that the old effect is DAC-disabled and audibly silent after natural completion and `sfx_stop_all()`, including stop after completion. On immediate reuse, first prove that the old effect remains disabled, then evaluate the new effect independently.
- Verify header byte `0x143 == 0x80` and DMG boot, then run Emulicious, SameBoy, and BGB where available and physical CGB/DMG hardware where accessible. Record every unrun surface.

### Required Validation Commands

```bash
make -C examples/sfx_quickstart clean all
make -C examples/sfx_quickstart romusage
make -C examples/sfx_quickstart run
make -C examples/sfx_quickstart generate
make -C examples/sfx_quickstart clean-generated
make -C examples/sfx_quickstart clean-all
```

Before leaving draft, `plan.md` MUST add the exact host-test command, fresh-export isolation command, register-trace procedure, numeric budgets, and per-channel listening protocol. Document every check that could not be run.

## Migration Path

1. Use this spec as the only design authority. The former Copilot prompt was deleted by this spec change; its historical revision remains linked in References.
2. Complete or incorporate spec 008 before adding root `include/` and `src/` SFX files.
3. Integrators MUST include `sfx.h`, call `sfx_init()`, maintain an example-owned mask, and call `sfx_update()` once per VBlank. Custom definitions MUST be static Bank-0 `const` objects with program lifetime.
4. Scripts MUST use single-channel symbolic operations and end with DAC disable. There are no existing saved data, runtime APIs, or user projects to migrate.

## Implementation Checklist

- [ ] Behavior and acceptance criteria are unambiguous
- [ ] Spec 008 layout dependency is satisfied
- [ ] hUGEDriver toolchain, ABI, storage, and channel ownership blockers are resolved
- [ ] Numeric memory/cycle budgets and validation protocols are approved
- [ ] Public API and single-channel script validation are implemented
- [ ] Runtime, independent preset variants, and example are complete
- [ ] Host tests and fresh-export/no-tracker build pass
- [ ] Target build passes with GBDK-2020 4.6.0 and required header mode
- [ ] ROM/RAM/HRAM/stack/cycle usage was reviewed against approved budgets
- [ ] Required emulator and hardware scenarios passed or limitations are documented
- [ ] `docs/sfx.md`, user-facing docs, and `specs/STATUS.md` are updated

## Future Enhancements

None proposed in this spec.

## Open Questions

These are blockers to advancing beyond **draft**, not assumptions to implement around:

- What assembler/linker/object conversion or GBDK-compatible port can build the pinned hUGEDriver source and exported song, with which exact tool and tracker versions?
- Can static and dynamic evidence prove CH4 inert and identify every global-register write during `hUGE_dosound()` for explicit approval? If not, how must the driver, song, or mute policy change?
- What numeric ROM/WRAM/HRAM/stack/cycle budgets and per-channel listening/trace protocol are acceptable?
- What are the exact preset scripts and song export? Every preset variant and the song require independent review. Stop/silence writes are fixed by this spec but still require trace and listening validation.
- Can all initial runtime, preset, driver, and song arrays be verified in nonbanked Bank-0 storage? If not, a separate banking spec is required.
- Which emulator and physical-hardware surfaces are available? Every unavailable surface MUST remain an explicit validation limitation.

## Evidence and Verification

This is an original proposal. No SFX implementation, build, host test, emulator run, or physical-hardware test has been performed for spec 009.

On 2026-12-31, source research covered spec 008; the former prompt and its Git history; installed GBDK-2020 4.6.0 `ChangeLog`, `include/gbdk/version.h`, `include/gb/hardware.h`, and `examples/gb/sound/sound.c`; and hUGEDriver’s pinned `README.md`, `include/hUGEDriver.h`, and `hUGEDriver.asm`. These sources establish the proposed layout, GBDK version, register names/offsets, hUGEDriver’s published integration/update/mute interfaces, its public-domain dedication, and the README’s integration-owned NR52 → NR51 → NR50 setup sequence. The initialization table turns that source example into an explicit acceptance requirement; it is not evidence of a working GBDK build or hardware run. These sources do not establish a working driver build, channel ownership, SFX behavior, or audio quality.

Automated access to the Pan Docs audio-register page was unavailable during research. Details requiring additional hardware documentation or measurement remain blockers and validation items, not established facts.

## References

- [GitHub issue #12](https://github.com/kadraman/GBDK-QuickStart/issues/12)
- [Spec 008: Framework and Example Separation](../008-framework-example-separation/spec.md)
- [Original Copilot proposal at its historical Git revision](https://github.com/kadraman/GBDK-QuickStart/blob/63769620fdcad59626477ee64c16699987e993b7/docs/sound-effects-lib.md) — deleted from the current tree by this spec change; retained here for comparison
- [GBDK-2020](https://github.com/gbdk-2020/gbdk-2020) — installed version 4.6.0 inspected locally
- [hUGEDriver README at the pinned commit](https://github.com/SuperDisk/hUGEDriver/blob/d6863d29472e1e2fa75e75c3c826cda7e70b0c8e/README.md)
- [hUGEDriver public header at the pinned commit](https://github.com/SuperDisk/hUGEDriver/blob/d6863d29472e1e2fa75e75c3c826cda7e70b0c8e/include/hUGEDriver.h)
- [hUGEDriver RGBDS implementation at the pinned commit](https://github.com/SuperDisk/hUGEDriver/blob/d6863d29472e1e2fa75e75c3c826cda7e70b0c8e/hUGEDriver.asm)
- [Pan Docs: Audio Registers](https://gbdev.io/pandocs/Audio_Registers.html) — further reading; automated access was unavailable during research
