---
title: "<Feature Title>"
id: 0
slug: "<kebab-slug>"
status: draft
origin: original # original | reconstructed
baseline: "" # Full HEAD SHA; required when origin is reconstructed
authors: ["<github-handle>"]
created: "<YYYY-MM-DD>"
updated: "<YYYY-MM-DD>"
issue: "<https://github.com/kadraman/GBDK-QuickStart/issues/N>"
area: gameplay # library | gameplay | assets | audio | build | docs | testing | ci
---

# Feature Specification: <Feature Title>

Status values: `draft` | `specified` | `planned` | `in-progress` | `complete` | `superseded` | `wont-do`. See `specs/README.md` for the lifecycle.

## Summary

Describe the feature in 2-4 sentences for players or developers using this template.

## Problem Statement

What limitation does this solve? Include current behavior and why it is insufficient.

## Requirements

List concrete, testable requirements using MUST/SHOULD language. Include non-goals explicitly.

## Proposed Solution

### Behavior

Describe expected game, library, asset, or tooling behavior without prescribing unnecessary implementation detail.

### Player or Developer Surface

Document changes to controls, game states, sprite behavior, public headers, generator definitions, Makefile targets, or environment variables.

### Asset and Build Surface

Identify affected `res/**/definition.py` files, generated outputs, `tools/` scripts, ROM flags, and banked data.

### Examples

Provide before/after examples, including controls, build commands, generated files, or ROM usage output when relevant.

## Implementation Plan

### Areas Touched

Identify expected paths, for example:

- `src/lib/`
- `src/game/`
- `res/`
- `tools/`
- `Makefile`
- `docs/`

### Step-by-Step Plan

Break implementation into small, reviewable steps. Move the detailed plan to `plan.md` and ordered work to `tasks.md` when implementation starts.

### Backward Compatibility

State impacts on existing states, public APIs, assets, saved data, build commands, and generated files.

### Hardware and Compatibility Considerations

Cover ROM/RAM usage, bank switching, VBlank timing, memory limits, emulator differences, and physical Game Boy Color behavior where relevant.

## Testing Strategy

### Automated Tests

List host-side or generator tests to add or update. If none are practical, explain why.

### Emulator and Hardware Scenarios

List the states, inputs, collisions, animations, audio, or asset loads that must be smoke-tested.

### Required Validation Commands

```bash
make all
make romusage
# For behavior changes, when an emulator is available:
make run
```

Document any check that could not be run rather than claiming it passed.

## Migration Path

If existing users or projects are affected, provide exact upgrade and regeneration steps.

## Implementation Checklist

- [ ] Behavior and acceptance criteria are unambiguous
- [ ] Implementation is complete in the planned areas
- [ ] Asset definitions and generated outputs are synchronized
- [ ] Tests were added or updated where practical
- [ ] `make all` passes
- [ ] `make romusage` was reviewed
- [ ] Required emulator scenarios passed or limitations are documented
- [ ] User-facing docs and `specs/STATUS.md` are updated

## Future Enhancements

List follow-ups explicitly out of scope and link a GitHub issue for each.

## Open Questions

List unresolved decisions. Resolve or explicitly defer them before marking the spec `complete`.

## Evidence and Verification

For reconstructed baselines, link exact source evidence and list only checks actually performed, with dates, results, and limitations. Distinguish source inspection from build, emulator, and physical-hardware validation. Never mark an unrun check as passed.

## References

Link related specs, issues, PRs, GBDK documentation, and hardware references.
