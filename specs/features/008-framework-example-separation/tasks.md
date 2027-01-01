# Tasks: Framework and Example Separation

Spec: [`spec.md`](spec.md) · Plan: [`plan.md`](plan.md) · ID: `008`

Status: `planned` — no implementation task has started. Execute in order; a failed gate stops dependent work. Mutable evidence stays outside the checkout until task 16 copies the reviewed results into the spec and links them.

## Execution Conventions

- Run each numbered task from the repository root in a **new Bash shell**. Every command block starts with `set -euo pipefail`; no shell variable is assumed to survive from another task. Read recorded tree IDs/manifests from the external evidence directory and verify them instead. Parse asset manifests only with `asset_manifest.py`; never source or evaluate external evidence as shell code.
- Create one evidence directory outside the checkout, for example `export SPEC008_EVIDENCE_DIR=$(mktemp -d /tmp/gbdk-spec008.XXXXXX)`, and reuse that same directory in every later shell rather than creating a fresh one per task. Set and export `SPEC008_EVIDENCE_DIR`, `SPEC008_TEMP_ROOT`, `GBDK_HOME`, and, for emulator tasks, `EMULICIOUS_HOME` in every new shell. Each block checks the variables it uses and rejects an evidence directory inside the checkout. Current workstation tool values are `/Users/klee/.local/share/gbdk` and `/Users/klee/.local/share/emulicious`.
- Create a separate external temporary root, for example `export SPEC008_TEMP_ROOT=$(mktemp -d /tmp/gbdk-spec008-tmp.XXXXXX)`, and reuse it. Every block that creates exports or archives canonicalizes and validates this parent **before** its first `mktemp`, then uses explicit `$temp_root/...` templates; never rely on ambient `TMPDIR`. `export_tree.sh` and `validate_cleaning.sh` follow the same precreation rule. Emulator PID files are the intentional exception and are created only inside the validated external evidence directory.
- Set `SPEC008_SPEC_DIR` to the current spec directory when a task needs it: initially `$PWD/specs/features/008-framework-example-separation`, then `$PWD/specs/complete/008-framework-example-separation` after the task 16 move. Do not leave post-move commands or recorded references pointing at the old location.
- Validation exports and archives are disposable, must be outside both the checkout and evidence directory, and must remain until their evidence is captured. Never run `force_banks.py` in the working checkout. Tasks 6 and 7 have the only explicit working-checkout smoke exceptions described below; all comparative generation and cleaning-target validation occurs in disposable exports.
- Fresh-export validation requires a clean, fully committed checkpoint. Record and archive the exact `HEAD^{tree}` ID; the temporary-index alternative is not allowed. A dirty or incomplete export is a failed check, not evidence. Mutable logs, PID files, and tree-ID files must not be written into the checkout during validation.
- Interactive emulator steps use the PID-recording wrapper, a fresh unique PID file, a readiness wait, an explicit `read` prompt, and EXIT/ERR cleanup traps. Enable Bash job control (`set -m`) and supervise each background launch by its process-group ID; cleanup waits the same 15 seconds as readiness, signals the whole group even if PID publication failed, escalates to SIGKILL after a 15-second SIGTERM timeout, verifies removal, reaps direct children with a bounded five-second wait, and propagates every cleanup failure as nonzero. Stop and wait for each emulator before any subsequent cleaning or export deletion. A successful `make run` return is not a passed scenario.
- `tree-id.txt` is the active validation tree consumed by tasks 9–14. Task 15 records `final-tree-id.txt` and copies that exact ID over `tree-id.txt` before any final rerun; later tasks must never recompute `HEAD` after evidence writes.

## Approval and Evidence Gate

- [x] **1. Approve the plan and mark spec 008 `planned`.** — `spec.md`, `plan.md`, `specs/STATUS.md`, issue #10

  **Depends on:** maintainer approval of the state API, `framework.mk` variables, generator CLI, and banking gate in `plan.md`.

  **Done when:** the spec and plan status are `planned`, STATUS shows `planned`, and issue #10 has a comment linking both files. Keep the issue open. Use the actual approval date for frontmatter `updated`.

- [ ] **2. Record pre-move build, forced-bank, and emulator evidence; make a go/no-go decision.** — disposable pre-move exports, `tests/host/` validation helpers and host tests, external `pre-move-*` evidence

  **Depends on:** 1.

  **Actions:** create `force_banks.py` with the exact mappings in `plan.md` and the executable PID-recording `emulicious-wrapper.sh` specified in `plan.md`. The bank helper must canonicalize the export and invoking checkout, refuse an export at or below that checkout or containing `.git`, modify only the supplied disposable export, and fail if an expected `#pragma bank 255` line or output file is missing. Pre-move state title/gameplay/gameover/win map to banks 1/2/3/4; `bg_title`/`bg_gameplay`/`bg_gameover`/`bg_win`/`font` map to banks 5/6/7/8/9. These temporary fixed banks are validation-only and are never delivered.

  Create `tests/host/validate_emulator_checklist.py` with CLI `--checklist <file> --mode <pre-move|quickstart|minimal|root|post-fixed> --evidence-dir <dir> --scenario <exact-name> [...]`. Scenario names must be nonempty single-line labels without `:`. The helper must parse UTF-8 files as data, never execute them, and match scenario names literally and require exactly one anchored row per expected scenario in the form `- <scenario>: <PASS|FAIL|UNRUN>: <nonblank evidence>`. Treat every line whose first non-whitespace characters are `- ` as a row, require rows to start at column zero, and reject indented, unexpected, duplicate, and malformed rows and blank evidence; reject every `FAIL`; and require `PASS` for every `pre-move` and `post-fixed` scenario. For other modes, permit `UNRUN` only with exactly one matching row in `approved-limitations.md` in the form `- <scenario>: APPROVED: <maintainer> | <YYYY-MM-DD> | <nonblank rationale>`, with a real calendar date and nonblank maintainer/rationale. Apply the same column-zero rule to approvals and reject indented, malformed, or duplicate approval rows; well-formed approvals for other scenarios may share the file. Any violation exits nonzero.

  Create `tests/host/asset_manifest.py` with `validate --manifest <file>` and `remove|assert --manifest <file> --variable <NAME> --export <dir> --root <res-dir>` commands. It must parse exactly the two expected nonblank single-line assignments `QUICKSTART_GENERATED_ASSETS='...'` and `MINIMAL_GENERATED_ASSETS='...'` as data, never source or evaluate the file, and reject missing/duplicate assignments, every other nonblank line, empty lists, duplicate assets within either list, non-single-space separators, and basenames not matching `[A-Za-z_][A-Za-z0-9_]*`. `remove` and `assert` must canonicalize the existing export and root, require the root inside the export, and resolve every C/H/PNG target before access; require each target to be a direct child of the canonical root so traversal and symlink escapes fail before deletion. `remove` must use Python file operations rather than shell `rm` and verify absence with `os.path.lexists`; `assert` must require regular non-symlink files. Host tests must cover duplicate/unexpected/malformed checklist rows, blank evidence and approval fields, invalid dates, manifest traversal/code-shaped content/duplicates/invalid identifiers, and symlink escapes, with outside sentinels proven untouched.

  Add host tests for all four helpers and the actual gate shell paths. The gate regression must seed an older-checkpoint `GO` and a same-checkpoint `GO`, exercise the actual rendered failed build/emulator reruns and cleanup, and include missing `GBDK_HOME`, missing `EMULICIOUS_HOME`, and invalid or repository-local `SPEC008_TEMP_ROOT` failures after the seed. It must prove those early failures also overwrite `NO-GO`, and that task 3 entry accepts only the exact current clean checkpoint-bound `GO` while rejecting stale/plain `GO`, a dirty or changed checkout, and repository-local evidence. Factor shared gate operations into a tested helper if needed; include any such additional helper in this commit.

  Review and commit only these validation helpers and their host tests before running the clean-checkpoint block; never commit mutable evidence.

  **Build and capture evidence:**

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  printf 'NO-GO\n' > "$evidence/pre-move-gate.txt"
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${EMULICIOUS_HOME:?Set EMULICIOUS_HOME for emulator evidence}"
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  test -z "$(git status --porcelain --untracked-files=all)"
  head_sha=$(git rev-parse HEAD)
  head_tree=$(git rev-parse 'HEAD^{tree}')
  base_sha=$(git merge-base HEAD origin/main)
  base_tree=$(git rev-parse "$base_sha^{tree}")
  test "$(git cat-file -t "$head_sha")" = commit
  test "$(git cat-file -t "$head_tree")" = tree
  test "$(git cat-file -t "$base_sha")" = commit
  test "$(git cat-file -t "$base_tree")" = tree
  test -f "$PWD/tests/host/force_banks.py"
  test -x "$PWD/tests/host/emulicious-wrapper.sh"
  test -f "$PWD/tests/host/validate_emulator_checklist.py"
  test -f "$PWD/tests/host/asset_manifest.py"
  TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
  base=$(mktemp -d "$temp_root/export.XXXXXX")
  archive=$(mktemp "$temp_root/archive.XXXXXX")
  base=$(cd "$base" && pwd -P)
  archive_dir=$(cd "$(dirname "$archive")" && pwd -P)
  archive=$archive_dir/$(basename "$archive")
  printf '%s\n' "$head_sha" > "$evidence/pre-move-head-sha.txt"
  printf '%s\n' "$head_tree" > "$evidence/pre-move-head-tree-id.txt"
  printf '%s\n' "$base_sha" > "$evidence/pre-move-base-sha.txt"
  printf '%s\n' "$base_tree" > "$evidence/pre-move-base-tree-id.txt"
  printf '%s\n' "$base" > "$evidence/pre-move-export-path.txt"
  git archive --format=tar --output="$archive" "$base_tree"
  tar -xf "$archive" -C "$base"
  git ls-tree -r --name-only "$base_tree" > "$evidence/pre-move-tree-files.unsorted.txt"
  LC_ALL=C sort "$evidence/pre-move-tree-files.unsorted.txt" > "$evidence/pre-move-tree-files.txt"
  (cd "$base" && find . -type f -print | sed 's#^\./##') > "$evidence/pre-move-export-files.unsorted.txt"
  LC_ALL=C sort "$evidence/pre-move-export-files.unsorted.txt" > "$evidence/pre-move-export-files-relative.txt"
  find "$base" -type f -print > "$evidence/pre-move-export-files.txt"
  cmp "$evidence/pre-move-tree-files.txt" "$evidence/pre-move-export-files-relative.txt"
  make -C "$base" GBDK_HOME="$GBDK_HOME" clean all
  make -C "$base" GBDK_HOME="$GBDK_HOME" romusage > "$evidence/pre-move-romusage.txt"
  cp "$base/obj/quickstart.map" "$evidence/pre-move-quickstart.map"
  cp "$base/obj/quickstart.noi" "$evidence/pre-move-quickstart.noi"
  python3 "$PWD/tests/host/force_banks.py" --export "$base" --layout pre-move
  make -C "$base" GBDK_HOME="$GBDK_HOME" clean all
  make -C "$base" GBDK_HOME="$GBDK_HOME" romusage > "$evidence/pre-move-fixed-romusage.txt"
  cp "$base/obj/quickstart.map" "$evidence/pre-move-fixed-quickstart.map"
  cp "$base/obj/quickstart.noi" "$evidence/pre-move-fixed-quickstart.noi"
  test -z "$(git status --porcelain --untracked-files=all)"
  ```

  The archived object is the recorded **tree ID**, not merely the baseline commit ID. The clean `HEAD` commit/tree identify the validation-tooling checkpoint; the baseline commit/tree identify the unmodified pre-move source. The canonical `SPEC008_TEMP_ROOT` parent is validated before the explicit-template `base` and `archive` creations, so repository-local `TMPDIR` values cannot create artifacts in the checkout; a post-write clean check confirms that extraction, builds, and bank forcing did not dirty the working tree. The sorted Git tree listing and extracted file listing must match before any build, and the explicit absolute `find "$base" -type f` artifact must be retained.

  **Emulator procedure:** launch the fixed-bank ROM through the required wrapper in the same shell used for the manual checklist. The wrapper atomically publishes its PID before `exec`; the block waits for that fresh PID file, supervises the direct background job as a process group, traps failures, escalates cleanup if necessary, uses a bounded direct-child reap, and propagates cleanup failure:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  gate_decision=NO-GO
  gate_complete=0
  printf 'NO-GO\n' > "$evidence/pre-move-gate.txt"
  : "${EMULICIOUS_HOME:?Set EMULICIOUS_HOME for emulator evidence}"
  export EMULICIOUS_HOME
  base=$(cat "$evidence/pre-move-export-path.txt")
  test -d "$base"
  test -f "$base/obj/quickstart.gbc"
  wrapper=$PWD/tests/host/emulicious-wrapper.sh
  test -x "$wrapper"
  test -f "$PWD/tests/host/validate_emulator_checklist.py"
  set -m
  active_pidfile=
  active_pgid=
  active_launcher_pid=

  wait_for_emulator() {
      local pidfile=$1
      local pid
      for _ in {1..15}; do
          if [ -s "$pidfile" ]; then
              pid=$(cat "$pidfile")
              case "$pid" in
                  ''|*[!0-9]*) echo 'Invalid emulator PID' >&2; return 1 ;;
              esac
              if kill -0 "$pid" 2>/dev/null; then
                  return 0
              fi
          fi
          sleep 1
      done
      echo "Emulator PID was not published in $pidfile" >&2
      return 1
  }

  process_group_exists() {
      local pgid=$1
      [ -n "$pgid" ] && kill -0 -- "-$pgid" 2>/dev/null
  }

  stop_emulator() {
      local pidfile=$1
      local pgid=$2
      local pid=
      local result=0
      if [ -s "$pidfile" ]; then
          pid=$(cat "$pidfile")
          case "$pid" in
              ''|*[!0-9]*)
                  echo 'Invalid emulator PID' >&2
                  pid=
                  result=1
                  ;;
          esac
      fi
      if [ -z "$pgid" ]; then
          echo 'Missing emulator process group' >&2
          return 1
      fi
      if ! process_group_exists "$pgid"; then
          if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
              echo "Emulator PID $pid is outside process group $pgid" >&2
              return 1
          fi
          return "$result"
      fi
      if ! kill -TERM -- "-$pgid" 2>/dev/null; then
          if process_group_exists "$pgid"; then
              echo "Could not signal emulator process group $pgid" >&2
              return 1
          fi
      fi
      for _ in {1..15}; do
          if ! process_group_exists "$pgid"; then
              return "$result"
          fi
          sleep 1
      done
      echo "Emulator process group $pgid did not stop after SIGTERM; sending SIGKILL" >&2
      if process_group_exists "$pgid"; then
          if ! kill -KILL -- "-$pgid" 2>/dev/null; then
              if process_group_exists "$pgid"; then
                  echo "Could not kill emulator process group $pgid" >&2
                  return 1
              fi
          fi
      fi
      for _ in {1..5}; do
          if ! process_group_exists "$pgid"; then
              return "$result"
          fi
          sleep 1
      done
      echo "Emulator process group $pgid still exists after SIGKILL" >&2
      return 1
  }

  validate_checklist() {
      local checklist=$1
      local name=$2
      shift 2
      python3 "$PWD/tests/host/validate_emulator_checklist.py" \
          --checklist "$checklist" \
          --mode "$name" \
          --evidence-dir "$evidence" \
          --scenario "$@"
  }

  reap_launcher() {
      local pid=$1
      for _ in {1..5}; do
          if ! kill -0 "$pid" 2>/dev/null; then
              wait "$pid" 2>/dev/null || :
              return 0
          fi
          sleep 1
      done
      echo "Launcher $pid still exists; refusing an unbounded wait" >&2
      return 1
  }

  cleanup() {
      status=$?
      trap - EXIT ERR
      set +e
      cleanup_status=0
      if [ -n "$active_pgid" ]; then
          for _ in {1..15}; do
              if [ -s "$active_pidfile" ]; then
                  break
              fi
              if ! process_group_exists "$active_pgid"; then
                  break
              fi
              sleep 1
          done
          if ! stop_emulator "$active_pidfile" "$active_pgid"; then
              cleanup_status=1
          fi
      fi
      if [ -n "$active_launcher_pid" ]; then
          if ! reap_launcher "$active_launcher_pid"; then
              cleanup_status=1
          fi
      fi
      if [ "$cleanup_status" -ne 0 ]; then
          echo 'Emulator cleanup failed' >&2
          status=1
      fi
      if [ "${gate_complete:-0}" -ne 1 ]; then
          printf 'NO-GO\n' > "$evidence/pre-move-gate.txt"
      fi
      exit "$status"
  }
  trap cleanup EXIT
  trap 'exit 1' ERR

  pidfile=$(mktemp "$evidence/pre-move-emulator.XXXXXX")
  rm -f "$pidfile"
  active_pidfile=$pidfile
  printf '%s\n' "$pidfile" > "$evidence/pre-move-pidfile-path.txt"
  EMULICIOUS_PID_FILE="$pidfile" "$wrapper" "$base/obj/quickstart.gbc" &
  emulator_launcher_pid=$!
  # With set -m, this background job's PID is also its process-group ID.
  active_launcher_pid=$emulator_launcher_pid
  active_pgid=$emulator_launcher_pid
  wait_for_emulator "$pidfile"
  emulator_pid=$(cat "$pidfile")
  test "$emulator_pid" = "$emulator_launcher_pid"
  cp "$pidfile" "$evidence/pre-move-emulator.pid"
  cat > "$evidence/pre-move-checklist.md" <<'EOF'
  # Pre-move forced-bank manual results

  Replace each PENDING with PASS: <evidence>, FAIL: <evidence>, or UNRUN: <reason>. GO requires every row to be PASS with evidence.

  - title -> gameplay: PENDING
  - gameplay -> game over: PENDING
  - gameplay -> win: PENDING
  - multi-bank rendering: PENDING
  - multi-bank collision and const-data access: PENDING
  - raw callback/descriptor access: PENDING
  EOF
  read -r -p "Record every pre-move result in $evidence/pre-move-checklist.md, then press Enter to stop Emulicious: " _
  if validate_checklist "$evidence/pre-move-checklist.md" pre-move \
      'title -> gameplay' 'gameplay -> game over' 'gameplay -> win' \
      'multi-bank rendering' 'multi-bank collision and const-data access' \
      'raw callback/descriptor access'; then
      gate_decision=GO
  fi
  stop_emulator "$pidfile" "$active_pgid"
  # The emulator was intentionally terminated; reap its direct child with a bounded wait.
  reap_launcher "$emulator_launcher_pid"
  test -z "$(git status --porcelain --untracked-files=all)"
  head_sha=$(cat "$evidence/pre-move-head-sha.txt")
  head_tree=$(cat "$evidence/pre-move-head-tree-id.txt")
  test "$(git cat-file -t "$head_sha")" = commit
  test "$(git cat-file -t "$head_tree")" = tree
  test "$(git rev-parse HEAD)" = "$head_sha"
  test "$(git rev-parse 'HEAD^{tree}')" = "$head_tree"
  if [ "$gate_decision" = GO ]; then
      printf 'GO %s %s\n' "$head_sha" "$head_tree" > "$evidence/pre-move-gate.txt"
  else
      printf 'NO-GO\n' > "$evidence/pre-move-gate.txt"
  fi
  test "$gate_decision" = GO
  active_pidfile=
  active_pgid=
  active_launcher_pid=
  gate_complete=1
  ```

  **Done when:** the clean HEAD and baseline commit/tree IDs, normal and forced-bank maps, ROM logs, verified export file list, fresh PID, and named manual checklist are saved outside the checkout; the fixed map proves distinct state/asset banks; and `pre-move-gate.txt` contains exactly `GO <clean-HEAD-commit> <clean-HEAD-tree>` only after every mandatory scenario has `PASS` with evidence, emulator cleanup succeeds, and the clean checkout's current `HEAD`/`HEAD^{tree}` still match the recorded checkpoint. Both the build and emulator blocks overwrite any existing gate with `NO-GO` immediately after evidence canonicalization and before every tool, temp-root, or checkpoint check, and the emulator cleanup overwrites any existing gate with `NO-GO` whenever its success path has not completed. Any `FAIL`, `UNRUN`, duplicate/unexpected/malformed result, missing result/evidence, stale checkpoint, build failure, unavailable emulator, or cleanup failure therefore cannot reuse an older `GO`; stop before task 3 for a separate bug/spec and scope decision. Do not start a trampoline redesign under this spec.

## Implementation

- [ ] **3. Relocate generic framework files and implement the example-supplied state API.** — `include/`, `src/`, `tests/host/state_machine_test.c`

  **Depends on:** 2 with a documented go decision for the current, unchanged checkpoint. The entry check must canonicalize and reject repository-local evidence, require a clean checkout, validate both recorded Git object types, require current `HEAD` and `HEAD^{tree}` to equal the task 2 records, and require the exact gate line `GO <recorded-HEAD-commit> <recorded-HEAD-tree>`. Do not edit source files until this entry check passes:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to the task 2 evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  test -z "$(git status --porcelain --untracked-files=all)"
  head_sha=$(cat "$evidence/pre-move-head-sha.txt")
  head_tree=$(cat "$evidence/pre-move-head-tree-id.txt")
  gate=$(cat "$evidence/pre-move-gate.txt")
  test "$(git cat-file -t "$head_sha")" = commit
  test "$(git cat-file -t "$head_tree")" = tree
  test "$(git rev-parse HEAD)" = "$head_sha"
  test "$(git rev-parse 'HEAD^{tree}')" = "$head_tree"
  test "$gate" = "GO $head_sha $head_tree"
  ```

  **Actions:** move `src/lib/include/{sprite,sprite_manager,states,utils}.h` to `include/` and `src/lib/src/{sprite,sprite_manager,state_machine,utils}.c` to `src/`. Remove Quickstart IDs, descriptor externs, `state_win.h`, and the hardcoded registry. Implement the exact `int16_t GameStateID`, `GameStateRegistry`, `state_machine_init()`, and dispatch contracts in `plan.md`; keep framework files in Bank 0 and other generic APIs unchanged. Generic `states.h` includes only `<stdint.h>`; example headers using `BANKREF_EXTERN` include `<gbdk/platform.h>` themselves.

  **Done when:** root framework files contain no Quickstart/example dependency and this passes:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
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
  ```

  Tests cover dense registration, negative IDs, `255`, `256`, `INT16_MAX`, `INT16_MIN`, count boundaries, NULL callbacks, cleanup -> init order, same-state restart, and no update before registration/selection. Values outside `int16_t`, including literals such as `65536` that a caller may convert before function entry, are documented as outside the API contract rather than tested as representable inputs.

- [ ] **4. Move Quickstart code and assets; add its self-contained registry.** — `examples/quickstart/`

  **Depends on:** 3.

  **Actions:** move `src/game/` to `examples/quickstart/src/` and root `res/` to `examples/quickstart/res/`, preserving relative state/sprite/definition roles and all 21 generated C/H/PNG files. Add `src/quickstart_states.h/.c` exactly as shown in `plan.md`: the header includes `<gbdk/platform.h>` and `states.h`; the C file has no bank pragma and defines the dense entries and registry. Call `state_machine_init(&quickstart_registry)` immediately before the existing initial `switch_state(STATE_TITLE_SCREEN)` in `src/main.c`. Update includes only; do not directly edit generated data.

  **Done when:** no `src/game/` or root `res/` remains, Quickstart IDs/descriptors/entries/registry/count are example-owned, the header compiles standalone, and valid state IDs and transition code are unchanged.

- [ ] **5. Refactor asset generators around explicit, contained asset roots.** — `tools/`, `tests/host/test_asset_generators.py`

  **Depends on:** 4.

  **Actions:** implement `--assets-root`, explicit master arguments, and the aggregate/category semantics in `plan.md`. Individual category generators fail on missing/empty categories; the master skips absent/empty categories but fails at aggregate zero and reports the generated basenames so example Makefiles can verify expected outputs. Centralize safe `NAME` validation and resolved-path containment in `tools/gbc_asset_builder.py` and use it for every C/H/PNG write. Preserve generated comment identifiers and conditional sprite autobanking.

  **Done when:** tests prove discovery/output only under the supplied root; missing/invalid/aggregate-empty roots fail; minimal background/font generation succeeds with no sprite directory; external definitions cannot redirect output; and `../escape`, absolute names, separators, and invalid C identifiers are rejected. Run:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
  ```

- [ ] **6. Extract `framework.mk` and the Quickstart/root Makefiles.** — `framework.mk`, `examples/quickstart/Makefile`, `Makefile`, `tests/host/test_makefile.py`

  **Depends on:** 3–5.

  **Actions:** implement every variable, source-to-object formula, input precondition, and duplicate-output check in `plan.md`. All source/asset lists must be absolute, fully defined before `framework.mk` is included, lexically normalized, and contained under their owned roots; examples must not append or override them afterward. Host tests must also resolve existing paths to reject symlink escapes and enforce safe generated basenames and contained `.o` mappings. Preserve relative subdirectories and tool overrides. Quickstart owns its sources, assets, includes, `EXAMPLE_LCCFLAGS=-Wl-yt0x1B -Wm-yc`, and legacy `convert`. Path-update only the existing seven `png2asset` commands to `examples/quickstart/res`; preserve the stale input list and known `background`/`bg_gameplay` drift rather than repairing it. Each example `generate` target must verify every `EXAMPLE_GENERATED_ASSETS` basename has C/H/PNG outputs and fail on missing/partial outputs. Reduce root `Makefile` to delegation only for all eight current targets. The following direct checked-in-input build is the sole Quickstart/root working-checkout smoke exception: it may run `clean all`, but must not run generation and is not cleaning-target validation.

  **Done when:** host Makefile tests cover relative subdirectory object mappings, duplicate-output rejection, rejection of relative input lists, rejection of every empty required path variable in the guard harness plus separate framework-derivation tests, rejection of lists first defined after the include, rejection of post-include input assignments, outside-root and `..` escape rejection, existing-path symlink escape rejection with `Path.resolve()`, safe non-canonical normalization, full `EXAMPLE_GENERATED_ASSETS` and `EXAMPLE_NAME` identifier/separator validation, relative generator/ROM and traversal-name fixtures, normalized derived-path containment, and assertions that every source maps to a contained `.o`; they also cover root delegation, static `convert` paths, and failure on missing/partial expected generation outputs. This direct checked-in-input smoke build passes before generation:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
  make -C examples/quickstart GBDK_HOME="$GBDK_HOME" clean all
  make -C examples/quickstart GBDK_HOME="$GBDK_HOME" romusage
  make GBDK_HOME="$GBDK_HOME" clean all
  make GBDK_HOME="$GBDK_HOME" romusage
  test -f examples/quickstart/obj/quickstart.gbc
  ```

  Task 9 separately proves that `all` cannot invoke a generator and asserts in a fresh export that no root `obj/quickstart.gbc` is produced. Do not use the working checkout's ignored legacy `obj/` artifact as an absence check; this smoke build is not that proof.

- [ ] **7. Add the independent minimal example and record its asset manifest.** — `examples/minimal/`, `$SPEC008_EVIDENCE_DIR/examples.env`

  **Depends on:** 2 and 6.

  **Actions:** add its Makefile, `src/main.c`, self-contained example-owned state/registry, background/font definitions, and static identifying screen. Use no Quickstart code or assets. Generate and review initial C/H/PNG outputs, then check them in. This initial minimal generation and the following `clean all` are the sole minimal working-checkout smoke exception; they create and smoke-test the new checked-in inputs, not comparative generation or cleaning-target evidence. All later generation and cleaning runs use disposable exports. Use its own cartridge flags (proposed `-Wl-yt0x19 -Wm-yc`) and verify the resulting header/configuration. Record actual asset basenames in the external `$SPEC008_EVIDENCE_DIR/examples.env` as exactly two nonblank single-line data assignments `QUICKSTART_GENERATED_ASSETS='...'` and `MINIMAL_GENERATED_ASSETS='...'`, with single-space separators, no duplicates within either list, and no other nonblank content, for later generation and cleaning assertions. The file is consumed only by `asset_manifest.py`, never sourced by a shell.

  **Done when:** minimal has checked-in generated C/H/PNG, provides all required common targets, has no `convert` target, its empty sprite category does not fail master generation, and this passes:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  python3 tests/host/asset_manifest.py validate --manifest "$evidence/examples.env"
  make -C examples/minimal GBDK_HOME="$GBDK_HOME" clean all
  make -C examples/minimal GBDK_HOME="$GBDK_HOME" romusage
  test -f examples/minimal/obj/minimal.gbc
  ```

- [ ] **8. Add export tooling and consolidated dependency/host checks.** — `tests/host/export_tree.sh`, `tests/host/test_framework_dependencies.py`, `tests/host/`

  **Depends on:** 3–7.

  **Actions:** create `export_tree.sh` with interface `tests/host/export_tree.sh <tree-id> <empty-destination> [pathspec ...]`. It must use `set -euo pipefail`, verify `git cat-file -t <tree-id>` is `tree`, require an empty destination outside the checkout and outside `SPEC008_EVIDENCE_DIR` when that variable is set, validate the canonical destination and archive parents before any creation, write the archive to an explicit `$SPEC008_TEMP_ROOT/...` temporary file outside both locations, extract without a pipeline, and compare the extracted files with the selected Git tree entries. Callers validate `SPEC008_TEMP_ROOT` before creating the empty destination; the helper repeats the parent checks before its own archive creation. Add comment-aware dependency checks for root `include/`, `src/`, and `framework.mk` plus tailored generic-tool checks: `tools/` must not contain Quickstart-specific asset lists or hardcoded root-`res` output, while generic example CLI documentation remains allowed. Verify root `Makefile` contains delegation only and test `export_tree.sh` with valid, invalid-tree, nonempty-destination, inside-checkout-destination, and inside-evidence-destination inputs.

  **Done when:**

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  test_dir=$(mktemp -d "$temp_root/state-machine-test.XXXXXX")
  trap 'rm -rf "$test_dir"' EXIT
  TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
  cc -std=c89 -Wall -Wextra -pedantic -Iinclude \
    tests/host/state_machine_test.c src/state_machine.c \
    -o "$test_dir/state-machine-test"
  "$test_dir/state-machine-test"
  ```

  passes without exclusions that hide Quickstart coupling or unsafe generator roots.

  After reviewing and committing tasks 3–8, set ambient `TMPDIR="$PWD/.spec008-hostile-tmp"` without creating that directory and rerun the preceding host block. Its per-command `TMPDIR`/`SPEC008_TEMP_ROOT` overrides must keep every Python fixture under the validated external `temp_root`. The explicit path/symlink absence assertions and clean check in the following checkpoint block are the hostile-ambient-`TMPDIR` no-creation regression; any repository-local fixture directory, file, or symlink fails before tree IDs are recorded. A mutation run that creates only the empty hostile directory must prove the checkpoint exits nonzero even though `git status` alone would not report it. Then establish the active validation tree. This is the only initial tree-recording step; task 9 and later export tasks consume this file rather than recomputing `HEAD`:

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  test ! -e "$repo_root/.spec008-hostile-tmp"
  test ! -L "$repo_root/.spec008-hostile-tmp"
  test -z "$(git status --porcelain --untracked-files=all)"
  checkpoint_sha=$(git rev-parse HEAD)
  tree_id=$(git rev-parse 'HEAD^{tree}')
  test "$(git cat-file -t "$checkpoint_sha")" = commit
  test "$(git cat-file -t "$tree_id")" = tree
  printf '%s\n' "$checkpoint_sha" > "$evidence/checkpoint-sha.txt"
  printf '%s\n' "$tree_id" > "$evidence/tree-id.txt"
  ```

## Assets and Generated Files

- [ ] **9. Prove direct fresh-export builds with generators absent.** — disposable Quickstart-only, minimal-only, and root-alias exports, external `fresh-export-*` evidence

  **Depends on:** 6–8 and the clean, fully committed checkpoint recorded in task 8.

  **Actions:** verify the clean checkout and consume the exact active tree ID recorded in `$SPEC008_EVIDENCE_DIR/tree-id.txt`; do not recompute or replace it in this task. Record export file lists. Archive **without `tools/`** so any erroneous `all: generate` dependency fails instead of passing unnoticed. Save build and ROM-usage logs in the external evidence directory, outside the exports.

  **Done when:** all three forms build and report ROM usage with no generator available:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  test -z "$(git status --porcelain --untracked-files=all)"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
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
  tests/host/export_tree.sh "$tree_id" "$q" framework.mk include src examples/quickstart
  test ! -e "$q/tools"
  test ! -e "$q/examples/minimal"
  find "$q" -type f -print > "$evidence/fresh-quickstart-files.txt"
  {
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/fresh-quickstart-build.log" 2>&1
  test -f "$q/examples/quickstart/obj/quickstart.gbc"

  m=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$m" framework.mk include src examples/minimal
  test ! -e "$m/tools"
  test ! -e "$m/examples/quickstart"
  find "$m" -type f -print > "$evidence/fresh-minimal-files.txt"
  {
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/fresh-minimal-build.log" 2>&1
  test -f "$m/examples/minimal/obj/minimal.gbc"

  r=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$r" Makefile framework.mk include src examples/quickstart
  test ! -e "$r/tools"
  test ! -e "$r/examples/minimal"
  find "$r" -type f -print > "$evidence/fresh-root-files.txt"
  {
      make -C "$r" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$r" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/fresh-root-build.log" 2>&1
  test -f "$r/examples/quickstart/obj/quickstart.gbc"
  test ! -e "$r/obj/quickstart.gbc"
  ```

- [ ] **10. Verify generation content and isolation against independent references.** — `tests/host/compare_generated.py`, fresh generated/reference exports, external `generation-*` evidence

  **Depends on:** 2 and 9.

  **Actions:** recreate all exports from the recorded active tree ID; do not reuse shell paths from task 9. Quickstart generation is compared with pre-move `res/` at the recorded baseline **commit ID**. `compare_generated.py --baseline` therefore takes a commit ID, must be run from the Git repository, and must read baseline blobs through Git rather than through the mutable forced-bank export. Minimal generation is compared with a **separate pristine export of the checked-in minimal tree**, not with itself and not with the nonexistent pre-move minimal example. Root-alias Quickstart output is compared with the direct Quickstart result. Before each generation target runs, call task 2's `asset_manifest.py remove` for every expected C/H/PNG output in the Quickstart, minimal, and root-alias **generation** exports and verify absence; never `source` the manifest, evaluate its contents, or pass its entries to shell `rm`. The helper's exact two-assignment parser, identifier validation, canonical export/root containment, direct-child checks, and symlink rejection apply to every deletion. Keep the separate minimal reference export pristine. After generation, call `asset_manifest.py assert` before comparing so a no-op or partial generator fails. The comparator checks C/H bytes and decoded PNG pixels; binary-only PNG differences are logged without claiming binary determinism.

  **Done when:** this standalone block and the comparator pass, and all logs are saved:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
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
  base_sha=$(cat "$evidence/pre-move-base-sha.txt")
  base_tree=$(cat "$evidence/pre-move-base-tree-id.txt")
  test "$(git cat-file -t "$tree_id")" = tree
  test "$(git cat-file -t "$base_sha")" = commit
  test "$(git cat-file -t "$base_tree")" = tree
  test "$(git rev-parse "$base_sha^{tree}")" = "$base_tree"

  q=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$q" framework.mk include src tools examples/quickstart
  m=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$m" framework.mk include src tools examples/minimal
  r=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$r" Makefile framework.mk include src tools examples/quickstart
  m_ref=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$m_ref" examples/minimal

  manifest=$evidence/examples.env
  python3 tests/host/asset_manifest.py validate --manifest "$manifest"
  python3 tests/host/asset_manifest.py remove --manifest "$manifest" \
      --variable QUICKSTART_GENERATED_ASSETS \
      --export "$q" --root "$q/examples/quickstart/res"
  python3 tests/host/asset_manifest.py remove --manifest "$manifest" \
      --variable MINIMAL_GENERATED_ASSETS \
      --export "$m" --root "$m/examples/minimal/res"
  python3 tests/host/asset_manifest.py remove --manifest "$manifest" \
      --variable QUICKSTART_GENERATED_ASSETS \
      --export "$r" --root "$r/examples/quickstart/res"

  {
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" generate
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" all
  } > "$evidence/generation-quickstart.log" 2>&1
  {
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" generate
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" all
  } > "$evidence/generation-minimal.log" 2>&1
  {
      make -C "$r" GBDK_HOME="$GBDK_HOME" generate
      make -C "$r" GBDK_HOME="$GBDK_HOME" all
  } > "$evidence/generation-root.log" 2>&1

  python3 tests/host/asset_manifest.py assert --manifest "$manifest" \
      --variable QUICKSTART_GENERATED_ASSETS \
      --export "$q" --root "$q/examples/quickstart/res"
  python3 tests/host/asset_manifest.py assert --manifest "$manifest" \
      --variable MINIMAL_GENERATED_ASSETS \
      --export "$m" --root "$m/examples/minimal/res"
  python3 tests/host/asset_manifest.py assert --manifest "$manifest" \
      --variable QUICKSTART_GENERATED_ASSETS \
      --export "$r" --root "$r/examples/quickstart/res"

  test ! -e "$q/res" && test ! -e "$q/examples/minimal"
  test ! -e "$m/res" && test ! -e "$m/examples/quickstart"
  test ! -e "$r/res" && test ! -e "$r/examples/minimal"
  python3 tests/host/compare_generated.py \
      --baseline "$base_sha" \
      --quickstart-generated "$q" \
      --root-alias-generated "$r" \
      --minimal-reference "$m_ref" \
      --minimal-generated "$m" \
      > "$evidence/generation-comparison.log" 2>&1
  ```

## Validation

- [ ] **11. Exercise cleaning targets independently and inspect `convert` statically.** — `tests/host/validate_cleaning.sh`, fresh full-tree export per surface and cleaning row, external `target-matrix.md` evidence

  **Depends on:** 2 and 9–10. No emulator has been started by these tasks; emulator coverage is deliberately later in task 13.

  **Actions:** create `tests/host/validate_cleaning.sh` with interface `tests/host/validate_cleaning.sh --tree-id <id> --evidence <dir> --manifest <examples.env>`. The script must use `set -euo pipefail`, verify the tree ID, call task 2's `asset_manifest.py validate` for both nonempty asset manifests, reject an evidence directory inside the checkout, validate `SPEC008_TEMP_ROOT` before any export/archive creation and use explicit templates there, and call `export_tree.sh` for every export. It must never `source` or evaluate the manifest. For **each** of `clean`, `clean-generated`, and `clean-all`, it must create three new full-tree exports for Quickstart, minimal, and root-alias checks, never reusing an export across surfaces or cleaning rows. `clean` builds first so object removal is tested; `clean-generated` starts with checked-in generated files; `clean-all` builds first so both object and generated removal are tested.

  For every basename in the applicable manifest, the script must call `asset_manifest.py assert` or `remove` to check C/H/PNG presence or absence as appropriate, using that row's canonical export and resource root; it must not implement a separate shell parser or deletion path. `clean` removes only `obj/`; `clean-generated` removes generated C/H/PNG but preserves definitions and existing `obj/`; `clean-all` removes both. After asserting each cleaning row's presence/absence contract, explicitly call `asset_manifest.py remove` for any remaining expected C/H/PNG outputs in that row's disposable export and verify absence before its regeneration step; then call `asset_manifest.py assert` to prove every expected output was recreated and rebuild successfully where applicable. This prevents checked-in or cleaning-surviving outputs from satisfying a no-op generator. Integration fixtures must prove traversal, code-shaped content, duplicate/invalid entries, and symlink escapes fail without touching outside sentinels. Save commands and logs under `$SPEC008_EVIDENCE_DIR/target-matrix/`. The script must also save static `grep -n -A12 '^convert:'` output for Quickstart and `grep -n -A5 '^convert:'` for root, and fail if minimal provides `convert`. It must never execute `convert` or start an emulator.

  **Done when:** this standalone command exits 0 and the complete per-surface/per-target log matrix exists:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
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
  tests/host/validate_cleaning.sh \
      --tree-id "$tree_id" \
      --evidence "$evidence" \
      --manifest "$evidence/examples.env"
  test -f "$evidence/target-matrix/quickstart-clean.log"
  test -f "$evidence/target-matrix/minimal-clean-generated.log"
  test -f "$evidence/target-matrix/root-clean-all.log"
  test -f "$evidence/convert-quickstart.txt"
  test -f "$evidence/convert-root.txt"
  ```

  `all`, `generate`, and `romusage` evidence comes from tasks 9–10; `run` evidence comes from task 13.

- [ ] **12. Capture post-relocation ROM usage, export lists, and bank maps.** — fresh post-build exports, external `romusage-*` evidence

  **Depends on:** 9–11.

  **Actions:** recreate Quickstart, minimal, and root-alias exports from the recorded tree ID; do not reuse an export already cleaned in task 11. Build and save `romusage` output, export file lists, and each `quickstart.map/.noi` or `minimal.map/.noi` under distinct evidence names.

  **Done when:** this standalone capture block succeeds and the subsequent review is recorded:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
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
  tests/host/export_tree.sh "$tree_id" "$q" framework.mk include src examples/quickstart
  find "$q" -type f -print > "$evidence/post-quickstart-files.txt"
  {
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/post-quickstart-romusage.log" 2>&1
  cp "$q/examples/quickstart/obj/quickstart.map" "$evidence/post-quickstart.map"
  cp "$q/examples/quickstart/obj/quickstart.noi" "$evidence/post-quickstart.noi"

  m=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$m" framework.mk include src examples/minimal
  find "$m" -type f -print > "$evidence/post-minimal-files.txt"
  {
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/post-minimal-romusage.log" 2>&1
  cp "$m/examples/minimal/obj/minimal.map" "$evidence/post-minimal.map"
  cp "$m/examples/minimal/obj/minimal.noi" "$evidence/post-minimal.noi"

  r=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$r" Makefile framework.mk include src examples/quickstart
  find "$r" -type f -print > "$evidence/post-root-files.txt"
  {
      make -C "$r" GBDK_HOME="$GBDK_HOME" clean all
      make -C "$r" GBDK_HOME="$GBDK_HOME" romusage
  } > "$evidence/post-root-romusage.log" 2>&1
  cp "$r/examples/quickstart/obj/quickstart.map" "$evidence/post-root-quickstart.map"
  cp "$r/examples/quickstart/obj/quickstart.noi" "$evidence/post-root-quickstart.noi"
  ```

  ROM_0/ROM_1 and every banked region are reviewed against historical Quickstart ROM_0 **3,771 bytes** and ROM_1 **10,924 bytes**; unexpected growth is explained; descriptor/asset banks and callback/const-data accesses are compared with task 2. Exact equality is not required, and compilation alone is not runtime proof.

- [ ] **13. Complete target-form emulator runs, forced-bank scenarios, and available hardware checks.** — fresh exports, `tests/host/emulicious-wrapper.sh`, `tests/host/validate_emulator_checklist.py`, external `emulator-*` and `hardware.md` evidence

  **Depends on:** 2 and 12.

  **Actions:** use the executable wrapper and strict data-only checklist validator created and committed in task 2. It atomically writes `$$` to a fresh `EMULICIOUS_PID_FILE` and then `exec java -jar "$EMULICIOUS_HOME/Emulicious.jar" "$@"`, so the recorded PID is the actual Java process. Override `EMULICIOUS` with that wrapper for each required `run` target. Create fresh exports from the recorded active tree ID. Use a separate fixed-bank Quickstart export and run `force_banks.py --layout post-move` before building it. Every run uses a unique PID file, removes the temporary file before launch, waits for PID readiness, records a named per-scenario checklist, and installs EXIT/ERR cleanup. With `set -m`, the background `make` PID is also its process-group ID; the wrapper and Java inherit that group even after `make` returns. Cleanup uses the same 15-second publication deadline, can signal the group without a PID file, escalates from SIGTERM to SIGKILL, verifies group removal, waits for the direct `make` child, uses bounded launcher reaping during cleanup, and propagates every cleanup failure as nonzero. Stable `.pid` copies are evidence only and are never used for cleanup.

  **Done when:** each form below is run with its own PID file and manual checklist, every row has a result and evidence accepted by `validate_checklist`, and the shown interactive cleanup pattern completes in the **same shell**:

  ```bash
  set -euo pipefail
  : "${GBDK_HOME:?Set GBDK_HOME to GBDK-2020 4.6.0}"
  : "${EMULICIOUS_HOME:?Set EMULICIOUS_HOME for emulator evidence}"
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  export EMULICIOUS_HOME
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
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
  wrapper=$PWD/tests/host/emulicious-wrapper.sh
  test -x "$wrapper"
  test -f "$PWD/tests/host/validate_emulator_checklist.py"
  set -m
  active_pidfile=
  active_pgid=
  active_launcher_pid=

  wait_for_emulator() {
      local pidfile=$1
      local pid
      for _ in {1..15}; do
          if [ -s "$pidfile" ]; then
              pid=$(cat "$pidfile")
              case "$pid" in
                  ''|*[!0-9]*) echo 'Invalid emulator PID' >&2; return 1 ;;
              esac
              if kill -0 "$pid" 2>/dev/null; then
                  return 0
              fi
          fi
          sleep 1
      done
      echo "Emulator PID was not published in $pidfile" >&2
      return 1
  }

  process_group_exists() {
      local pgid=$1
      [ -n "$pgid" ] && kill -0 -- "-$pgid" 2>/dev/null
  }

  stop_emulator() {
      local pidfile=$1
      local pgid=$2
      local pid=
      local result=0
      if [ -s "$pidfile" ]; then
          pid=$(cat "$pidfile")
          case "$pid" in
              ''|*[!0-9]*)
                  echo 'Invalid emulator PID' >&2
                  pid=
                  result=1
                  ;;
          esac
      fi
      if [ -z "$pgid" ]; then
          echo 'Missing emulator process group' >&2
          return 1
      fi
      if ! process_group_exists "$pgid"; then
          if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
              echo "Emulator PID $pid is outside process group $pgid" >&2
              return 1
          fi
          return "$result"
      fi
      if ! kill -TERM -- "-$pgid" 2>/dev/null; then
          if process_group_exists "$pgid"; then
              echo "Could not signal emulator process group $pgid" >&2
              return 1
          fi
      fi
      for _ in {1..15}; do
          if ! process_group_exists "$pgid"; then
              return "$result"
          fi
          sleep 1
      done
      echo "Emulator process group $pgid did not stop after SIGTERM; sending SIGKILL" >&2
      if process_group_exists "$pgid"; then
          if ! kill -KILL -- "-$pgid" 2>/dev/null; then
              if process_group_exists "$pgid"; then
                  echo "Could not kill emulator process group $pgid" >&2
                  return 1
              fi
          fi
      fi
      for _ in {1..5}; do
          if ! process_group_exists "$pgid"; then
              return "$result"
          fi
          sleep 1
      done
      echo "Emulator process group $pgid still exists after SIGKILL" >&2
      return 1
  }

  validate_checklist() {
      local checklist=$1
      local name=$2
      shift 2
      python3 "$PWD/tests/host/validate_emulator_checklist.py" \
          --checklist "$checklist" \
          --mode "$name" \
          --evidence-dir "$evidence" \
          --scenario "$@"
  }

  reap_launcher() {
      local pid=$1
      for _ in {1..5}; do
          if ! kill -0 "$pid" 2>/dev/null; then
              wait "$pid" 2>/dev/null || :
              return 0
          fi
          sleep 1
      done
      echo "Launcher $pid still exists; refusing an unbounded wait" >&2
      return 1
  }

  cleanup() {
      status=$?
      trap - EXIT ERR
      set +e
      cleanup_status=0
      if [ -n "$active_pgid" ]; then
          for _ in {1..15}; do
              if [ -s "$active_pidfile" ]; then
                  break
              fi
              if ! process_group_exists "$active_pgid"; then
                  break
              fi
              sleep 1
          done
          if ! stop_emulator "$active_pidfile" "$active_pgid"; then
              cleanup_status=1
          fi
      fi
      if [ -n "$active_launcher_pid" ]; then
          if ! reap_launcher "$active_launcher_pid"; then
              cleanup_status=1
          fi
      fi
      if [ "$cleanup_status" -ne 0 ]; then
          echo 'Emulator cleanup failed' >&2
          status=1
      fi
      exit "$status"
  }
  trap cleanup EXIT
  trap 'exit 1' ERR

  run_target_emulator() {
      local name=$1
      local directory=$2
      local pidfile checklist scenario make_pid
      shift 2
      pidfile=$(mktemp "$evidence/${name}-emulator.XXXXXX")
      rm -f "$pidfile"
      active_pidfile=$pidfile
      printf '%s\n' "$pidfile" > "$evidence/${name}-pidfile-path.txt"
      EMULICIOUS="$wrapper" EMULICIOUS_PID_FILE="$pidfile" \
          make -C "$directory" GBDK_HOME="$GBDK_HOME" run \
          > "$evidence/${name}-run.log" 2>&1 &
      make_pid=$!
      # The wrapper and Java inherit this job-control process group.
      active_launcher_pid=$make_pid
      active_pgid=$make_pid
      wait "$make_pid"
      active_launcher_pid=
      wait_for_emulator "$pidfile"
      cp "$pidfile" "$evidence/${name}-emulator.pid"
      checklist=$evidence/${name}-checklist.md
      printf '# %s manual results\n\n' "$name" > "$checklist"
      printf 'Replace each PENDING with PASS: <evidence>, FAIL: <evidence>, or UNRUN: <reason>.\n\n' >> "$checklist"
      for scenario in "$@"; do
          printf -- '- %s: PENDING\n' "$scenario" >> "$checklist"
      done
      read -r -p "Record every $name result in $checklist, then press Enter to stop Emulicious: " _
      if ! validate_checklist "$checklist" "$name" "$@"; then
          return 1
      fi
      stop_emulator "$pidfile" "$active_pgid"
      active_pidfile=
      active_pgid=
      active_launcher_pid=
  }

  q=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$q" framework.mk include src tools examples/quickstart
  make -C "$q/examples/quickstart" GBDK_HOME="$GBDK_HOME" all \
      > "$evidence/quickstart-build.log" 2>&1
  run_target_emulator quickstart "$q/examples/quickstart" \
      'title -> gameplay' 'movement/jumping' 'pit/enemy damage' \
      'HUD' 'win' 'game over' 'rendering/collision'

  m=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$m" framework.mk include src tools examples/minimal
  make -C "$m/examples/minimal" GBDK_HOME="$GBDK_HOME" all \
      > "$evidence/minimal-build.log" 2>&1
  run_target_emulator minimal "$m/examples/minimal" \
      'static identification' 'frame-loop stability'

  r=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$r" Makefile framework.mk include src tools examples/quickstart
  make -C "$r" GBDK_HOME="$GBDK_HOME" all \
      > "$evidence/root-build.log" 2>&1
  run_target_emulator root "$r" \
      'title -> gameplay' 'movement/jumping' 'pit/enemy damage' \
      'HUD' 'win' 'game over' 'rendering/collision'

  q_fixed=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$tree_id" "$q_fixed" framework.mk include src tools examples/quickstart
  python3 "$PWD/tests/host/force_banks.py" --export "$q_fixed" --layout post-move
  make -C "$q_fixed/examples/quickstart" GBDK_HOME="$GBDK_HOME" clean all \
      > "$evidence/post-fixed-build.log" 2>&1
  cp "$q_fixed/examples/quickstart/obj/quickstart.map" "$evidence/post-fixed-quickstart.map"
  cp "$q_fixed/examples/quickstart/obj/quickstart.noi" "$evidence/post-fixed-quickstart.noi"
  run_target_emulator post-fixed "$q_fixed/examples/quickstart" \
      'distinct state/asset bank coverage' 'title -> gameplay' \
      'game over/win transitions' 'rendering' 'collision/const-data access' \
      'raw callback/descriptor access'
  ```

  Quickstart evidence covers title, START, movement/jumping, pit/enemy damage, HUD, win, game over, and forced distinct-bank transitions/rendering/collision. Minimal evidence covers static identification and frame-loop stability. Every expected scenario needs exactly one anchored row with nonblank evidence; duplicate, unexpected, and malformed rows block. `FAIL` always blocks. `UNRUN` is accepted only for non-banking scenarios when `$SPEC008_EVIDENCE_DIR/approved-limitations.md` already contains exactly one matching `- <exact scenario>: APPROVED: <maintainer> | <YYYY-MM-DD> | <nonblank rationale>` row with a real calendar date; malformed or duplicate approval rows block, and the validation block never creates this file. Every forced-bank (`post-fixed`) row must be `PASS` with evidence; `FAIL`, `UNRUN`, or missing evidence blocks. Record emulator versions and every unrun scenario in the named checklists. Record physical CGB hardware and version, or the explicit limitation, in `$SPEC008_EVIDENCE_DIR/hardware.md`. All emulators must be stopped before any later cleaning or export deletion.

- [ ] **14. Migrate documentation, configuration, and historical links.** — `README.md`, `CONTRIBUTING.md`, `AGENTS.md`, `docs/`, `.vscode/`, `.github/PULL_REQUEST_TEMPLATE.md`, `specs/_templates/`, baseline evidence links

  **Depends on:** 4–13 so final paths and results are known.

  **Done when:** all old `src/lib`, `src/game`, root `res`, root `obj`, direct-root build, and root-registry instructions are updated; canonical example commands and every root alias are documented; `convert` remains stale/unverified; VS Code include/launch/tasks point to the new ROM and include roots; incoming README anchors such as `#build-instructions` are preserved or every incoming link is retargeted; Codefence docs scan `examples` for Python definitions without claiming C/H coverage; managed Codefence blocks and FixBrief workflow/pricing are preserved; baseline evidence is pinned to `01086b532598ac0709568366ad8b0cc46d449956` or labeled pre-move. Spec 009 remains draft and its historical layout wording is updated without implementing SFX.

- [ ] **15. Declare a code-freeze tree and run final tooling and independent review.** — exact clean commit/tree, external `final-*` evidence

  **Depends on:** 8–14 and no further source, build, generator, test, or narrative documentation edits. Task 16's evidence/status metadata is the only permitted later change.

  **Actions:** commit all implementation and narrative documentation, preserve the pre-freeze evidence in a separate external directory, and run the following block at a clean `HEAD`. It records the freeze commit and tree externally, writes `final-tree-id.txt`, and copies that exact ID over the active `tree-id.txt` **before** any final rerun. The post-write clean check proves that evidence bookkeeping did not dirty the checkout.

  ```bash
  set -euo pipefail
  : "${SPEC008_EVIDENCE_DIR:?Set SPEC008_EVIDENCE_DIR to an external evidence directory}"
  repo_root=$(pwd -P)
  evidence=$(cd "$SPEC008_EVIDENCE_DIR" && pwd -P)
  case "$evidence" in
      "$repo_root"|"$repo_root"/*)
          echo 'SPEC008_EVIDENCE_DIR must be outside the checkout' >&2
          exit 1
          ;;
  esac
  : "${SPEC008_TEMP_ROOT:?Set SPEC008_TEMP_ROOT to an external temporary directory}"
  temp_root=$(cd "$SPEC008_TEMP_ROOT" && pwd -P)
  case "$temp_root" in
      "$repo_root"|"$repo_root"/*|"$evidence"|"$evidence"/*)
          echo 'SPEC008_TEMP_ROOT must be outside the checkout and evidence directory' >&2
          exit 1
          ;;
  esac
  test -z "$(git status --porcelain --untracked-files=all)"
  pre_freeze=$(mktemp -d "$temp_root/export.XXXXXX")
  pre_freeze=$(cd "$pre_freeze" && pwd -P)
  cp -R "$evidence/." "$pre_freeze/"
  printf '%s\n' "$pre_freeze" > "$evidence/pre-freeze-evidence-path.txt"
  freeze_sha=$(git rev-parse HEAD)
  freeze_tree_id=$(git rev-parse 'HEAD^{tree}')
  base_sha=$(cat "$evidence/pre-move-base-sha.txt")
  test "$(git cat-file -t "$freeze_sha")" = commit
  test "$(git cat-file -t "$freeze_tree_id")" = tree
  test "$(git cat-file -t "$base_sha")" = commit
  printf '%s\n' "$freeze_sha" > "$evidence/final-sha.txt"
  printf '%s\n' "$freeze_tree_id" > "$evidence/final-tree-id.txt"
  cp "$evidence/final-tree-id.txt" "$evidence/tree-id.txt"
  cmp "$evidence/final-tree-id.txt" "$evidence/tree-id.txt"
  test -z "$(git status --porcelain --untracked-files=all)"
  npx --no-install codefence scan --paths src tools examples \
      > "$evidence/final-codefence-scan.log" 2>&1
  npx --no-install codefence scan --only deps --deps-scope tree \
      > "$evidence/final-codefence-deps.log" 2>&1
  git diff --stat "$base_sha" "$freeze_sha" > "$evidence/final-diff-stat.txt"
  git diff --name-status "$base_sha" "$freeze_sha" > "$evidence/final-diff-names.txt"
  final_bin_dir=$(mktemp -d "$temp_root/final-host-bin.XXXXXX")
  trap 'rm -rf "$final_bin_dir"' EXIT
  final_host=$(mktemp -d "$temp_root/export.XXXXXX")
  tests/host/export_tree.sh "$freeze_tree_id" "$final_host"
  (
      cd "$final_host"
      TMPDIR="$temp_root" SPEC008_TEMP_ROOT="$temp_root" python3 -m unittest discover -s tests/host -p 'test_*.py'
      cc -std=c89 -Wall -Wextra -pedantic -Iinclude \
        tests/host/state_machine_test.c src/state_machine.c \
        -o "$final_bin_dir/state-machine-test"
      "$final_bin_dir/state-machine-test"
  ) > "$evidence/final-host-tests.log" 2>&1
  test -z "$(git status --porcelain --untracked-files=all)"
  ```

  **Done when:** the clean freeze commit/tree are recorded externally and `final-tree-id.txt` equals the active `tree-id.txt`; tasks 3 and 8's host/dependency checks are rerun from a fresh export of that final ID; tasks 9–13 are rerun using the recorded active ID without recomputing `HEAD`; the task 8 initial checkpoint block is **not** rerun; and the complete host/build/generation/target/emulator matrix passes, with every `UNRUN` accepted by the strict validator through exactly one complete, uniquely matched `APPROVED` limitation and no duplicate/malformed row, blank evidence/approval field, or waived `FAIL`. FixBrief plus an independent reviewer assess the exact `base_sha..freeze_sha` diff recorded above. Run and save the supported scans explicitly, recording that Codefence 0.3.0 does not cover C/H. Every finding is fixed or explicitly accepted with rationale, and all final logs are ready for task 16 to link from spec 008. Do not hide failures with `|| true`.

## Completion

- [ ] **16. Update evidence and status metadata, then revalidate the metadata-only change.** — `spec.md`, `plan.md`, `tasks.md`, `specs/STATUS.md`, spec 009 links, issue #10

  **Depends on:** 15 with every acceptance criterion satisfied or an explicitly approved limitation.

  **Actions:** set `SPEC008_SPEC_DIR` to the current spec directory and copy only the reviewed final logs, maps, checklists, gate decisions, any approved-limitations record, tree/commit IDs, and a relative-path evidence manifest from `$SPEC008_EVIDENCE_DIR` into `$SPEC008_SPEC_DIR/validation/`; do not copy disposable exports, active PID files, temporary unsorted lists, or absolute temporary-path manifests. Replace the original “no implementation” evidence with links to those actual results and complete accurate checklists/tasks. Only then move the whole spec directory to `specs/complete/008-framework-example-separation/` if complete. Update STATUS without changing next ID **010**, retarget spec 009's spec 008 links, and retarget **every** old spec/validation path in `spec.md`, `plan.md`, `tasks.md`, STATUS, evidence manifests, and dependent links. Set `SPEC008_SPEC_DIR` to the new complete directory for all post-move checks; no post-move command may use the old features path. Comment the result on issue #10 before closing it.

  **Done when:** Markdown links/fragments, frontmatter, STATUS, task completion, evidence-manifest relative paths, and dependent links are rechecked and independently reviewed **after these metadata edits and any directory move**. Copying reviewed validation evidence and changing status metadata are metadata-only changes; any source, build, generator, test, or narrative documentation content change after the code freeze returns to task 15 with a new frozen tree instead of relying on the earlier full-matrix result. If work stopped at a banking gate or another blocker, keep the spec active and record the blocker instead of marking complete.
