# Contributing to GBDK-QuickStart

## Development setup

### Prerequisites

- Git
- [GBDK-2020](https://github.com/gbdk-2020/gbdk-2020)
- Python 3 with Pillow for asset generation
- Emulicious and a Java runtime for emulator testing

Set `GBDK_HOME` to the GBDK-2020 installation. Set `EMULICIOUS_HOME` to the directory containing `Emulicious.jar`, or override `EMULICIOUS` with another emulator command. See `README.md` for details.

## Day-to-day commands

| Command | Purpose |
|---------|---------|
| `make all` | Build `obj/quickstart.gbc` |
| `make generate` | Regenerate PNG/C/H assets from Python definitions |
| `make convert` | Regenerate C/H assets from PNGs with `png2asset` |
| `make run` | Build and launch the ROM in Emulicious |
| `make romusage` | Inspect ROM bank usage |
| `make clean` | Remove build artifacts |

## Project layout

```text
src/lib/       Reusable sprite, state-machine, collision, and utility code
src/game/      Entry point, game states, and game-specific sprites
res/           Asset definitions and generated PNG/C/H files
tools/         Python asset generators
specs/         Active, complete, and archived engineering specifications
docs/          User and agent guides
.github/       Issue forms, PR template, and Copilot compatibility pointer
```

## Spec-driven changes

Follow [`specs/README.md`](specs/README.md) for the complete process. Reconstructed baselines for already implemented behavior live in `specs/complete/`, are marked `origin: reconstructed`, and are indexed in [`specs/STATUS.md`](specs/STATUS.md).

1. Open a feature, specification, or bug issue using the GitHub issue forms.
2. Assign the next ID from [`specs/STATUS.md`](specs/STATUS.md).
3. Create `specs/features/NNN-slug/spec.md` from the template and add the issue URL before opening an implementation PR.
4. Add `plan.md` and `tasks.md` when implementation starts.
5. Update the spec checklist and status as work progresses. Move the folder to `specs/complete/` or `specs/archive/` when it reaches a terminal state, and update the index.

Trivial docs or chores that do not change game behavior, public APIs, asset formats, or build contracts may skip a spec with a one-line justification in the PR.

## Pull requests

1. Branch from `main` using the spec naming convention when a spec exists.
2. Link the issue and spec in the PR, or explain the docs/chore exemption.
3. Run `make all` and review `make romusage` output.
4. Run `make generate` and review generated diffs when assets change.
5. Add or update automated tests where practical. This project currently relies primarily on builds, ROM inspection, and emulator smoke tests.
6. Run `make run` for behavior changes when an emulator is available; document any validation that could not be performed.
7. Update user-facing documentation, spec checklists, and `specs/STATUS.md` as required.

Keep changes minimal and avoid unrelated refactoring or generated-file churn.
