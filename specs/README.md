# Spec-Driven Development (GBDK-QuickStart)

Engineering behavior is specified in this tree. User-facing documentation stays under [`docs/`](../docs/) and in [`README.md`](../README.md). Do not invent behavior that is not specified here or in the existing documentation.

This is a lightweight, project-owned process. It is not GitHub Spec Kit and does not require the Specify CLI.

## When to open which GitHub issue

- **Feature** (`.github/ISSUE_TEMPLATE/feature.yml`): a product idea or improvement. Labeled `enhancement` and `needs triage`. When a spec folder is created, comment its path on the issue.
- **Specification** (`.github/ISSUE_TEMPLATE/spec.yml`): an engineering contract for game behavior, a library API, assets, or the build. Labeled `spec` and `needs-spec`.
- **Bug** (`.github/ISSUE_TEMPLATE/bug.yml`): a defect. Labeled `bug` and `needs triage`. If the fix changes specified behavior, update the linked spec or create a new one.

Maintainers should keep the labels referenced by the issue forms present in GitHub.

## Required artifacts

Every in-flight feature lives in `specs/features/NNN-slug/` and always has:

| File | Role |
|------|------|
| `spec.md` | WHAT and WHY, requirements, compatibility, and acceptance criteria. |

As work starts, add `plan.md` and `tasks.md`, copying from [`_templates/`](_templates/):

| File | Role |
|------|------|
| `plan.md` | Agreed implementation approach, areas touched, and risks. |
| `tasks.md` | Ordered, checkable units with repository paths and validation. |

## Reconstructed baseline specs

Existing behavior may be documented after implementation. These specs are historical reference contracts; they do not imply that a specification existed when the code was written.

- Store them under `complete/` with `status: complete` and `origin: reconstructed`.
- Record the full baseline HEAD SHA in `baseline` and the actual reconstruction date in `created` and `updated`.
- Start from [`_templates/baseline.md`](_templates/baseline.md). Link source evidence and list only checks actually performed, with results and limitations. Never claim unrun tests or emulator sessions passed.
- Describe actual behavior, including current coupling, limitations, and documentation discrepancies. Do not turn proposals or idealized designs into completed behavior.
- Index every baseline in [STATUS.md](STATUS.md). Future behavior changes require a new or updated spec.

## Status lifecycle

`draft` → `specified` → `planned` → `in-progress` → `complete` | `superseded` | `wont-do`

- `draft`: `spec.md` is being written.
- `specified`: `spec.md` is reviewable.
- `planned`: the implementation plan is agreed.
- `in-progress`: tasks are underway or partially shipped.
- On `complete`, move the folder to [`complete/`](complete/) and update [STATUS.md](STATUS.md).
- On `superseded` or `wont-do`, move the folder to [`archive/`](archive/) and update [STATUS.md](STATUS.md).

## Numbering and branches

1. Assign the next integer `NNN` from [STATUS.md](STATUS.md), one past the highest ID in use.
2. Use folder `specs/features/NNN-slug/` and branch `feat/NNN-slug`. Use `fix/NNN-slug` for a specified bug fix.
3. Put the GitHub issue URL in `spec.md` frontmatter (`issue:`) before opening an implementation PR.

## Areas

Use one of these `area` frontmatter values: `library`, `gameplay`, `assets`, `audio`, `build`, `docs`, `testing`, or `ci`. The same names may be used for `area:<name>` triage labels.

## Traceability

Implementation PRs for feature, spec, or behavior-changing bug issues must link both the issue and `spec.md`. Trivial docs or chores that do not change game behavior, public APIs, asset formats, or build contracts may skip this with a one-line justification in the PR.

## What agents must read

1. [`AGENTS.md`](../AGENTS.md) for repository-level instructions.
2. The relevant active folder under `specs/features/`; do not load every spec by default.
3. [STATUS.md](STATUS.md) to find related shipped specs, then open only those paths.

Shipped specs under `specs/complete/` remain authoritative for implemented behavior. `specs/archive/` is historical only.
