# Copilot compatibility pointer

The canonical instructions are agent-neutral and live in [`AGENTS.md`](../AGENTS.md). Detailed GBDK-2020 autobanking and asset workflow guidance is in [`docs/agent-instructions.md`](../docs/agent-instructions.md).

This file is retained only so GitHub Copilot can discover the shared guidance. Do not maintain a second copy of the rules here.

Codefence 0.3.0 does not scan `.c` or `.h` files; a passing scan is not GBDK C security validation. See [the Codefence guide](../docs/codefence.md).

<!-- codefence-guardrails:start -->
## Codefence guardrails (automatic)

**Run scans yourself. Do not wait for the user to ask.**

### Before finishing any task that changed code

1. Run in the terminal: `codefence scan --staged` (or `npm run codefence`).
2. Fix any findings reported by the scan (dependency manifests in the change set also trigger vulnerability checks).
3. Repeat until `codefence scan --staged` exits 0.

**Do not** complete the task while scans fail unless the user explicitly waives risk.

Prereqs: `codefence` CLI (`npm i codefence`).

<!-- codefence-guardrails:end -->
