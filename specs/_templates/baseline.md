---
title: "<Baseline Title>"
id: 0
slug: "<kebab-slug>"
status: complete
origin: reconstructed
baseline: "<full-HEAD-SHA>"
authors: ["<github-handle>"]
created: "<YYYY-MM-DD>"
updated: "<YYYY-MM-DD>"
issue: "N/A"
area: library # library | gameplay | assets | audio | build | docs | testing | ci
---

# Baseline Specification: <Baseline Title>

## Summary

Describe the implemented behavior in 2-4 sentences. State that this is a reconstruction of the baseline, not a specification written before implementation.

## Scope

Identify the paths, public interfaces, hardware behavior, and workflows covered. List explicit non-goals and related specs.

## Implemented Behavior

Document actual current behavior with concrete requirements, constants, defaults, control flow, and data formats. Include current coupling and workarounds rather than an idealized design.

## Public Interfaces and Data

List public headers, functions, environment variables, Makefile targets, definition fields, generated symbols, and file formats where applicable.

## Current Coupling and Limitations

Record framework/example coupling, hardcoded paths or policies, stale workflows, unverified banking or hardware assumptions, and other limitations relevant to future changes.

## Evidence and Verification

### Source Evidence

Link the exact source files, definitions, generated outputs, documentation, and relevant PRs used to reconstruct this baseline.

### Checks Actually Performed

List each command or inspection actually performed, its date, and its result. Distinguish source inspection from build, emulator, and physical-hardware validation. Explicitly list checks not performed.

## Documentation Discrepancies

Record differences between README/docs and actual behavior. Do not silently resolve them in favor of either source.

## References

Link related baseline specs, future specs, issues, PRs, GBDK documentation, and hardware references.
