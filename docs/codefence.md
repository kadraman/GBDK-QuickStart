# Codefence

Codefence 0.3.0 is installed as a project-local npm development dependency. It provides secure-coding and secret scans for supported file types, dependency vulnerability checks through OSV, AI-assistant guardrails, and a local pre-commit hook. Node.js 18.17 or newer is required.

## Commands

```bash
# Install the locked dependencies.
npm ci

# Scan staged changes, including dependency manifests in scope.
npm run codefence

# Scan explicit project paths without using the staging area.
npx --no-install codefence scan --paths src tools

# Query OSV for all discovered dependency manifests; requires network access.
npx --no-install codefence scan --only deps --deps-scope tree
```

Scan exit codes are 0 for no findings, 1 for findings, and 2 for usage or configuration errors. Do not hide a failing scan with `|| true`.

## C/header coverage limitation

**Codefence 0.3.0 does not scan `.c` or `.h` files.** The same limitation exists in the upstream `main` branch inspected during installation. A passing Codefence scan or pre-commit hook is therefore **not GBDK C security validation**.

The scanner currently supports `.ts`, `.tsx`, `.js`, `.jsx`, `.mjs`, `.cjs`, `.py`, `.java`, `.cs`, `.go`, `.rb`, `.json`, `.yaml`, `.yml`, `.env`, `.ini`, and `.conf`. In this repository, an explicit `src tools` scan covers the Python tools but skips the C sources and headers.

Continue to use the GBDK build, ROM-usage review, emulator testing, and C-aware security review. Evaluate a C-compatible scanner separately if automated C coverage is required.

## Configuration

Repository defaults live in `codefence-config.yml`. There are no repository-specific path exclusions, but Codefence's built-in Git-scan exclusions still apply. Explicit `--paths` scans can include paths that Git-based scans ignore.

Dependency scans use OSV and require network access when dependency manifests are in scope. Secret rules use the bundled default pack at `low` minimum confidence; review findings rather than assuming every result is exploitable.

## AI-assistant guardrails

`npm run install:guardrails-ai` installs or refreshes Codefence's managed blocks in:

- `AGENTS.md`
- `.claude/CLAUDE.md`
- `.github/copilot-instructions.md`
- `.cursor/rules/codefence-guardrails.mdc`

For `AGENTS.md`, `.claude/CLAUDE.md`, and `.github/copilot-instructions.md`, content outside `<!-- codefence-guardrails:start -->` and `<!-- codefence-guardrails:end -->` is preserved. `.cursor/rules/codefence-guardrails.mdc` is rewritten as a whole, so custom Cursor rules must be separate `.mdc` files. This repository keeps its C/header warning in `.cursor/rules/gbdk-codefence-coverage.mdc` for that reason.

Codefence 0.3.0 can also add a duplicate `# Agent instructions` heading to `AGENTS.md` on repeated installs. Review installer diffs after every upgrade and remove duplicate headings manually rather than applying the installer blindly.

## Git and IDE hooks

`npm run install:guardrails-hooks` installs:

- `.git/hooks/pre-commit` and `.git/hooks/codefence-run-hook.cjs` — local Git configuration, not tracked by Git.
- `.cursor/hooks.json` and `.kiro/hooks.json` — local IDE configuration containing machine-specific absolute paths; both are ignored by `.gitignore`.
- `.cursor/rules/codefence-guardrails.mdc` — portable AI rule content that is tracked.

Run the hook installer again on each development machine. Cache data under `.codefence/` is local and ignored. Use `git commit --no-verify` only when deliberately bypassing the hook.
