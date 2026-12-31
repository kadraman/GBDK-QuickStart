# Agent instructions (GBDK-QuickStart)

GBDK-QuickStart is a Game Boy Color template and example game built with GBDK-2020. Prioritize correctness, hardware compatibility, and reproducible asset generation over convenience.

This is the canonical entry point for all coding agents. Detailed shared guidance lives in `docs/agent-instructions.md`; `.github/copilot-instructions.md` is only a compatibility pointer.

## Authority

1. Active specs under `specs/features/`; find them via `specs/STATUS.md`.
2. Shipped specs under `specs/complete/` when changing that behavior; `specs/archive/` is historical only.
3. `README.md` and `docs/` for user-facing behavior and workflows.
4. `docs/agent-instructions.md` for autobanking and module rules.
5. `Makefile` and the existing source for actual build and API behavior.
6. Generated files under `res/` are outputs; their `definition.py` sources and the generators in `tools/` are the authority for asset changes.

Process: `specs/README.md`. Do not invent GBDK APIs, hardware behavior, or unspecified features. Check the installed GBDK headers/documentation when unsure, and ask when a required specification is missing.

## Project layout

- `src/lib/`: reusable library code and public headers; keep core engine code in Bank 0.
- `src/game/`: `main.c`, game states, and game-specific sprite modules.
- `res/`: generated assets plus the `definition.py` files that describe them.
- `tools/`: Python asset generators; these do not require GBDK.
- `specs/`: active, complete, and archived behavior contracts; see `specs/README.md`.

## Workflow

1. For behavior changes, open or update `specs/features/NNN-slug/spec.md`, assign the next ID from `specs/STATUS.md`, and add the issue URL before an implementation PR. Trivial docs/chores may skip this with a one-line justification.
2. Read the relevant specs, documentation, and source before editing. Preserve the reusable-library versus game-specific split.
3. For asset changes, edit the appropriate `definition.py` or source artwork, run `make generate`, and review the generated diffs. Use `make convert` only when intentionally choosing the `png2asset` workflow.
4. Follow `docs/agent-instructions.md` for `#pragma bank 255`, `BANKREF()`, `BANKREF_EXTERN()`, and `BANKED` declarations.
5. Build with `make all` and inspect bank usage with `make romusage`.
6. For behavior changes, perform an emulator smoke test with `make run` when an emulator is available.
7. Update the spec checklist/status, `specs/STATUS.md`, and user-facing docs. Move the spec folder to `complete/` or `archive/` when it reaches a terminal state.

## Constraints

- Keep `main.c`, interrupt handlers, and core library code in Bank 0 unless a documented exception applies.
- Autobank game states, game-specific sprite logic, and large const assets as documented; do not assign fixed bank numbers.
- Do not assume that reading autobanked const data automatically switches ROM banks.
- Prefer static/fixed-size data and C89-compatible C in ROM code. Do not introduce dynamic allocation, host APIs, or unrelated dependencies without a clear reason.

## Do not

- Load every file under `specs/complete/` or `specs/archive/` by default; use `specs/STATUS.md` to open only relevant paths.
- Change game behavior, public APIs, asset formats, or build contracts without a spec, except for justified trivial docs/chores.
- Edit generated `res/*.c`, `res/*.h`, or `res/*.png` files directly when a source definition exists.
- Put game-specific logic in `src/lib/` or move core library code into game modules.
- Assume another repository's specs, tooling, or workflows apply here.
- Claim that a build, test, or emulator run succeeded when it was not actually run.

## Verification guardrails

**Run checks yourself. Do not wait for the user to ask.**

Before finishing any task that changed code or assets:

1. Regenerate assets when their definitions changed and review the resulting diff.
2. Run `make all` with `GBDK_HOME` pointing to a working GBDK-2020 installation.
3. Run `make romusage` and investigate unexpected bank usage or linker failures.
4. Run an emulator smoke test for gameplay or hardware-behavior changes when possible.
5. Fix failures and repeat the relevant checks. Do not report completion while checks are failing unless the user explicitly waives the risk.
