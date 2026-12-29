# Setup Edit-in-Place Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a bare `qlaude setup` re-run asks for each saved setting, with Enter keeping the current value.

**Architecture:** `cmd_setup` in `bin/qlaude` detects edit mode, moves file-sourced values into `_d_*` defaults and lets the existing prompts run. `install.sh` passes `-y` when a config exists.

**Tech Stack:** POSIX sh, python3 pty test harness, `tests/stub_server.py`.

**Spec:** `docs/superpowers/specs/2026-12-29-setup-edit-in-place-design.md`

## Global Constraints

- Strict POSIX sh; `shellcheck -s sh --severity=style` and `dash -n` exit 0.
- Budgets: `bin/qlaude` 800 lines, `install.sh` 200, each test suite 400.
- The token never reaches argv or output; untrusted echoes go through `_asc`.
- `install.sha256` is regenerated with `sh tools/gen-checksum.sh`.
- No `.github/` or `AGENTS.md` edits.

## Review Focus

- Endpoint changed on macOS with an old Keychain item: the old token must not reach the new server (Task 1).
- Trailing `/` or `/v1` on a retyped, unchanged endpoint: not a change, token kept (Task 1).
- Mistyped menu number: keeps the current model, never silently picks 1 (Task 1).
- Saved model missing from the server's list: Enter still keeps it (Task 1).
- Installer update over an existing config: no questions, config unchanged (Task 2).

---

### Task 1: Editable re-run in `cmd_setup`

**Files:** Create `tests/test_setup_edit.sh`; modify `bin/qlaude` (`cmd_setup`, `usage`), `tests/test_keychain_mac.sh`, `install.sha256`, `README.md`.

**Interfaces:** Produces edit-mode flag `_ed` and defaults `_d_ep`, `_d_md`, `_d_ct`, `_d_ef` inside `cmd_setup`; `-y` and flag behaviour unchanged.

- [ ] **Step 1:** Write `tests/test_setup_edit.sh` on a pty against a two-model stub, seeded with model `alpha-one`, context `1000`, effort `low`. Pins: pick 2 saves `beta-two` and keeps the token; all-Enter leaves the config identical; `9` keeps `alpha-one` with a complaint; an unlisted current id survives Enter; typed text is saved as the id; retyped `/v1` endpoint keeps the token; a changed endpoint asks for a token, saves the new one, and does not keep the unlisted old model; new context and effort are saved; `--model` asks nothing; `-y` asks nothing.
- [ ] **Step 2:** Add Keychain pins to `tests/test_keychain_mac.sh`: a changed endpoint deletes the old item; an unchanged one leaves it and writes no token to the file; an item that cannot be deleted aborts with the config unchanged.
- [ ] **Step 3:** Run both suites. Expected: the new pins FAIL.
- [ ] **Step 4:** Implement edit mode. Run both suites. Expected: PASS.
- [ ] **Step 5:** Add the re-run sentence to `README.md`, regenerate the checksum, commit.

### Task 2: Installer updates ask nothing

**Files:** Modify `install.sh` (final setup call), `tests/test_installer.sh`.

- [ ] **Step 1:** Add a pin: a second pty installer run over the saved config prints no `endpoint URL` prompt and leaves `config.env` identical. Expected: FAIL.
- [ ] **Step 2:** Pass `-y` when `$CONFDIR/config.env` exists. Expected: PASS.
- [ ] **Step 3:** Run every gate in AGENTS.md §1, then commit.
