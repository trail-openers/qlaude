# Account-Dialog Default-Off Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `qlaude` launches Claude Code >= 2.1.339 without the "This session belongs to another account" resume block, while a user-exported `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=0` keeps the prompt recoverable per launch.

**Architecture:** one gated `export` line in `cmd_launch` of `bin/qlaude`, the name joined to the `QLAUDE_EXPORTS` contract constant (A6 gate), one row in the canonical env doc, one new offline test suite using the stand-in-claude harness from `tests/test_effort_env.sh`.

**Tech Stack:** POSIX sh (`dash`-clean), repo test runner `sh tests/run_tests.sh`, `tools/gen-checksum.sh`, `shellcheck -s sh --severity=style`.

**Spec:** `docs/superpowers/specs/2026-12-10-account-dialog-off-design.md`

## Global Constraints

- `bin/qlaude` stays one file, at most 600 physical lines (`tools/line_budget.sh`, ratchet-only; currently 599 — the plan spends the last line exactly).
- Strict POSIX sh in `bin/qlaude` and tests: no `[[ ]]`, arrays, `source`, `function`, `echo -e`, `$'…'`, `read -n`; `set -u`; every shipped script passes `shellcheck -s sh --severity=style` AND `dash -n`.
- Tests are offline against the stand-in claude harness only; never a live token-bearing endpoint.
- Every name `cmd_launch` exports must be in `QLAUDE_EXPORTS` and named in `docs/environment.md` (A6 gate in CI); the `QLAUDE_DEBUG=env` print block stays the 10 pinned contract names (do not add the new name there).
- No `.github/` edits. `install.sha256` must be regenerated after any `bin/qlaude` change (`sh tools/gen-checksum.sh`).
- Commits: Conventional Commits, ending with the session's attribution trailer. Branch `feature/account-dialog-off`.

## Review Focus

- User exports `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=0` and expects the stock prompt back → the value `0` must reach the child verbatim (a launcher that unconditionally overwrites would squash it — this is the exact bug #105 fixed for effort). Pinned in Task 1.
- User exports an empty value → equals unset, i.e. the default `1` applies (owner ruling 2026-11-18, same reading as NO_COLOR). Pinned in Task 1.
- Contract drift: name exported but missing from `QLAUDE_EXPORTS` or from `docs/environment.md` → CI A6 fails the PR. Pinned in Task 1 (constant grep) and satisfied by Task 2's doc row.
- Line budget: `bin/qlaude` lands at exactly 600; any further edit to the file needs a shrink first. Checked by the existing line-budget suite on every run.
- Debug surface: `QLAUDE_DEBUG=env` output must keep showing exactly the 10 pinned contract names (existing pin in `tests/test_launch.sh` must stay green untouched).

---

### Task 1: Failing test suite `tests/test_account_dialog.sh`

**Files:**
- Create: `tests/test_account_dialog.sh` (cap 400; target ~70 lines)
- Reference pattern: `tests/test_effort_env.sh` (harness), `tests/test_launch.sh:29-36` (shim)

**Interfaces:**
- Consumes: `bin/qlaude launch` with a fixture `config.env` (mode 0600) under `QLAUDE_CONFIG_DIR`, a stand-in claude in `PATH` that writes its own `env` to `$SHIM_ENV`; `env -i` isolation like `tests/test_effort_env.sh`.
- Produces: five PASS/FAIL pins named below, consumed by `tests/run_tests.sh` auto-discovery (glob `tests/test_*.sh`, no registration needed). Exit code = the harness `fail` flag.

- [ ] **Step 1: Write the suite** with this harness (copy structure from `tests/test_effort_env.sh`) and five pins:
  1. baseline — no export anywhere → child env contains `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1`
  2. user export `0` → child env contains the line `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=0` verbatim (anti-squash)
  3. user export `1` → child env contains `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1`
  4. user export empty string → child env contains `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1` (empty equals unset)
  5. contract pin, anti-vacuous for A6: `bin/qlaude` contains a line matching the `QLAUDE_EXPORTS='...'` constant AND that constant's value contains the word `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG`
  Header comment must state: offline, stand-in claude only; the reason (2.1.339 resume block) and the `=0` opt-out.

- [ ] **Step 2: Run it to verify it fails for the right reasons**

Run: `sh tests/test_account_dialog.sh; echo rc=$?`
Expected: FAIL on pins 1 and 4 (child env has no such line / has the empty export), FAIL on pin 5 (constant lacks the name); pins 2 and 3 PASS pre-change (a pass-through inherits the user value) — those two exist to catch an unconditional overwrite in Task 2, exactly as `tests/test_effort_env.sh` pin "config value does not also appear" does. rc=1. If pin 1 or 5 passes already, the test is vacuous — fix the test, not the expectation.

- [ ] **Step 3: Commit the failing suite**

```bash
git add tests/test_account_dialog.sh
git commit -m "test(launch): RED — account-dialog default not yet exported"
```

(commit message ends with the session attribution trailer)

### Task 2: Launcher export + contract + doc row (GREEN)

**Files:**
- Modify: `bin/qlaude:471` (`QLAUDE_EXPORTS` string), `bin/qlaude:532` (insert after the `QLAUDE_AUTO_MODE_SERVER` case line)
- Modify: `docs/environment.md` (one table row in "Why each variable matters", after the `QLAUDE_AUTO_MODE_MODEL` row)
- Modify: `install.sha256` (regenerate)
- Test: `tests/test_account_dialog.sh` (from Task 1), full suite `tests/run_tests.sh`

**Interfaces:**
- Consumes: Task 1's pins define the exact child-env lines.
- Produces: `cmd_launch` exports `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG="${CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG:-1}"`; `QLAUDE_EXPORTS` constant lists 11 names including it; `docs/environment.md` names it (A6 triple-consistency).

- [ ] **Step 1: Append the name to the contract constant** — on the `QLAUDE_EXPORTS=` line, after `CLAUDE_CODE_MAX_CONTEXT_TOKENS` append ` CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG` (inside the quotes; string edit, no new line).

- [ ] **Step 2: Insert the export line** immediately after the `QLAUDE_AUTO_MODE_SERVER` case line in `cmd_launch`:

```sh
    export CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG="${CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG:-1}"  # CC>=2.1.339 resume-consent prompt blocks resuming self-hosted sessions stamped claude.ai-owned; a user export wins (=0 restores the prompt, docs/environment.md)
```

- [ ] **Step 3: Run the new suite**

Run: `sh tests/test_account_dialog.sh; echo rc=$?`
Expected: 5 PASS, rc=0.

- [ ] **Step 4: Add the doc row** to `docs/environment.md`, after the `CLAUDE_CODE_AUTO_MODE_MODEL` + `CLAUDE_CODE_BG_CLASSIFIER_MODEL` row, same three-column shape: name `` `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG` ``, what it does (Claude Code >= 2.1.339 asks, on resume, whether a session whose history was written under a claude.ai account should continue under your token; the qlaude launcher exports `1` because you chose the destination by running `qlaude`; export `0` to bring the prompt back for that launch; a value you export yourself is never overwritten), and the wrong/missing column (under plain `claude` the stock prompt applies; the launcher's default covers only this one prompt). No host names; this file is public.

- [ ] **Step 5: Regenerate the checksum and run the full gates**

```bash
sh tools/gen-checksum.sh
sh tests/run_tests.sh          # expect: all PASS, rc=0 (433 pins + the 5 new)
shellcheck -s sh --severity=style bin/qlaude tests/test_account_dialog.sh   # exit 0
dash -n bin/qlaude && dash -n tests/test_account_dialog.sh                  # exit 0
sh tools/line_budget.sh        # exit 0; bin/qlaude == 600
```

Expected: every command exit 0. `wc -l bin/qlaude` prints exactly `600`.

- [ ] **Step 6: Commit**

```bash
git add bin/qlaude install.sha256 docs/environment.md
git commit -m "fix(launch): default Claude Code's account-resume prompt off"
```

(ends with the session attribution trailer; the ticket `Fixes #N` line goes in the PR body only)
