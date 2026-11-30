# Effort-Env Respect Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `CLAUDE_CODE_EFFORT_LEVEL=xhigh qlaude` works — a user's own exported effort beats the config effort for that launch, instead of being squashed by the launcher's unconditional export.

**Architecture:** One consumer-side change inside `cmd_launch` in `bin/qlaude`: validate the user-exported `CLAUDE_CODE_EFFORT_LEVEL` beside the existing `high→xhigh` mapping (line 510), then let the export site (line 531) prefer it via `${CLAUDE_CODE_EFFORT_LEVEL:-$QLAUDE_EFFORT}`. `config_parse` stays a pure loader; `_probe_claude` stays config-only. One sentence is added to the canonical exports table in `docs/environment.md`.

**Tech Stack:** POSIX sh (`set -u`, dash-compatible), shellcheck `-s sh --severity=style`, offline stand-in-claude test harness pattern from `tests/test_launch.sh`.

**Spec:** `docs/superpowers/specs/2026-11-23-effort-env-respect-design.md` (owner-approved Approach 1).

## Global Constraints

- Strict POSIX sh: no `[[ ]]`, arrays, `source`, `function` keyword, `echo -e`, `$'…'`, `read -n`; `set -u` everywhere. Every shipped shell file passes `shellcheck -s sh --severity=style` exit 0 **and** `dash -n` exit 0.
- Line caps (ratchet-only, gate `sh tools/line_budget.sh`): `bin/qlaude` ≤600 — it is at **599, so this change is net-zero physical lines**; every test file ≤400.
- All tests offline: stand-in claude / `tests/stub_server.py` only. **Never** point a test at a live token-bearing endpoint.
- No token in any argv; no `eval` of config contents; no `set -x` in launcher paths.
- `bin/qlaude` stays ONE file; `cmd_launch` never inspects positional argv (invariant I4/C4 — exec-source pins must stay green).
- README is single-source for user-facing reassurance; the exports table in `docs/environment.md` is canonical — doc changes go there, not README.
- Branch `feature/effort-env-respect` from `main` (`2abcb5c`); never push `main`; no force-push; squash-merge only. Conventional Commits, author Janni Turunen, commit message ends with the session's `Co-Authored-By:` attribution line.
- Before every push: `sh tests/run_tests.sh` green AND the public-repo hygiene grep (split-word idiom, single grep process) exit 1.
- Ticket filed only via the pi-rukas headless driver (dry-run → read `reviewedDigest` → `--file --reviewed-digest`, byte-identical `--context`, run from the qlaude CWD); duplicate gate exit 10 is never forced without the owner.

## Review Focus

- **Invalid effort value** (e.g. `bogus`, `ultra`): must warn on stderr naming the accepted set and fall back to the config effort — never silent, never forwarded to the server (a rejected enum would surface as an HTTP 400 the user cannot trace).
- **Empty export** (`CLAUDE_CODE_EFFORT_LEVEL= qlaude`): equals unset (owner ruling 2026-11-18, same reading as NO_COLOR) — config effort is used, no warning.
- **Exported `high`**: maps to `xhigh` with a visible note — a user value must not 400 the server, same as the config-side mapping already does.
- **No-export baseline**: with no user export, the child env must be byte-identical to today's behavior (config effort exported) — the pin that proves the feature didn't break the default path.
- **Probe isolation**: `_probe_claude` scrubs `CLAUDE_CODE_*` and keeps testing the config path — already pinned by `tests/test_probe_env.sh:49,59-60` (an exported `CLAUDE_CODE_EFFORT_LEVEL=garbage` must not reach the probe) and `:72-74` (config effort does); those pins must stay green — the fix is launch-only.

---

### Task 1: RED — effort-export test suite fails against current code

**Files:**
- Create: `tests/test_effort_env.sh` (new file, auto-discovered by `tests/run_tests.sh`)

**Interfaces:**
- Consumes: `bin/qlaude launch` end-to-end with a stand-in claude (harness pattern copied from `tests/test_launch.sh:21-51`), `QLAUDE_CONFIG_DIR` pointing at a fixture `config.env` with `QLAUDE_EFFORT=medium`.
- Produces: the five pins Task 2 must turn green; exit code 0 = pass, per the shared `t()` idiom.

- [x] **Step 1: Create `tests/test_effort_env.sh`** — header, `t()` and the stand-in-claude + fixture harness exactly as in `tests/test_launch.sh:1-42` (copy `SHIM_ARGV`/`SHIM_ENV` shim, chmod, `config.env` fixture — add the line `QLAUDE_EFFORT=medium` to the fixture), then two runners and five pins:

```sh
run_export() { # run_export <effort-value> — launch with the var exported
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ARGV="$tmp/argv" SHIM_ENV="$tmp/env" \
        CLAUDE_CODE_EFFORT_LEVEL="$1" \
        sh "$tool" launch
}
run_plain() { # launch with no CLAUDE_CODE_EFFORT_LEVEL anywhere
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ARGV="$tmp/argv" SHIM_ENV="$tmp/env" \
        sh "$tool" launch
}

# 1. Anti-vacuous baseline: no export → config effort reaches the child.
run_plain >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "baseline: config effort exported without a user value" 0 $?

# 2. A valid export wins over the config (the xhigh grief this fixes).
run_export xhigh >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=xhigh' "$tmp/env"
t "exported xhigh beats QLAUDE_EFFORT=medium" 0 $?
if grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"; then st=1; else st=0; fi
t "  config value does not also appear" 0 $st

# 3. Exported high maps to xhigh with a note (must never 400 the server).
run_export high >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=xhigh' "$tmp/env"
t "exported high is mapped to xhigh" 0 $?
grep -qi 'xhigh' "$tmp/err"
t "  the mapping note is printed" 0 $?

# 4. Invalid value warns naming the accepted set, falls back to config.
run_export bogus >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "invalid export falls back to config effort" 0 $?
grep -qiE 'not a|effort' "$tmp/err"
t "  invalid value warns on stderr" 0 $?
if grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=bogus' "$tmp/env"; then st=1; else st=0; fi
t "  invalid value never reaches the child env" 0 $st

# 5. Empty equals unset (owner ruling 2026-11-18, same as NO_COLOR).
run_export '' >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "empty export equals unset (config used)" 0 $?

exit "$fail"
```

- [x] **Step 2: Run it and watch it fail**

Run: `sh tests/test_effort_env.sh`
Expected: FAIL — pins 2 (both), 3 (both) and 4's warning pin fail; today the export is unconditional, so the child always sees the config `medium` and nothing warns. Pins 1, 4's fallback and never-reaches-child, and 5 pass already (they pin behavior that must not regress). **Read the failures before moving on** — if pin 2 passes, the harness leaked the parent env; fix the harness, not the code.

- [x] **Step 3: Hygiene-check the new test file alone**

Run: `shellcheck -s sh --severity=style tests/test_effort_env.sh && dash -n tests/test_effort_env.sh && wc -l tests/test_effort_env.sh`
Expected: both exit 0, line count ≤400. No commit yet (a failing test must not land alone).

### Task 2: GREEN — net-zero launcher change + canonical doc row

**Files:**
- Modify: `bin/qlaude:510` (append validation case before the line's trailing `# audit:` comment) and `bin/qlaude:531` (export site) — **zero net line additions, file stays 599/600**
- Modify: `docs/environment.md:48` (`CLAUDE_CODE_EFFORT_LEVEL` row, description cell)

**Interfaces:**
- Consumes: `tests/test_effort_env.sh` pins from Task 1; `QLAUDE_EFFORT` as set by `config_parse` (default `medium`, line 119) and mapped by the existing consumer case.
- Produces: unchanged public surface — no new exports (A6 `QLAUDE_EXPORTS` untouched: only `CLAUDE_CODE_EFFORT_LEVEL` is referenced, already in the contract), no new options, probe behavior identical.

- [x] **Step 1: Append the user-value validation case to line 510, before its trailing comment.** The existing statement (`case $QLAUDE_EFFORT in high) … ;; esac`) stays verbatim; append (same physical line, keeping the `# audit:` comment at the end, extended to mention the user case):

```sh
; case ${CLAUDE_CODE_EFFORT_LEVEL:-} in '' | low | medium | xhigh | max) : ;; high) CLAUDE_CODE_EFFORT_LEVEL=xhigh; err "note: CLAUDE_CODE_EFFORT_LEVEL=high is Claude Code's name; your server rejects it — using xhigh for this launch" ;; *) err "warning: CLAUDE_CODE_EFFORT_LEVEL='$CLAUDE_CODE_EFFORT_LEVEL' is not a Claude Code effort (low|medium|high|xhigh|max) — ignored, config effort used"; CLAUDE_CODE_EFFORT_LEVEL= ;; esac
```

Rationale for the two choices the signature leaves open: an invalid value is set to *empty* (not unset) so the `:-` expansion below falls back to config; `max` passes through like `medium` because the config path already passes it through unchanged (symmetry — no new 400 class invented here).

- [x] **Step 2: Change the export on line 531** from `CLAUDE_CODE_EFFORT_LEVEL="$QLAUDE_EFFORT"` to:

```sh
CLAUDE_CODE_EFFORT_LEVEL="${CLAUDE_CODE_EFFORT_LEVEL:-$QLAUDE_EFFORT}"
```

(`"${...}"` quoted so a value with spaces survives; unset or empty → config effort.)

- [x] **Step 3: Run the RED suite, watch it pass**

Run: `sh tests/test_effort_env.sh`
Expected: all pins PASS, exit 0.

- [x] **Step 4: Add the override sentence to the canonical doc.** Append to the description cell of the `CLAUDE_CODE_EFFORT_LEVEL` row (`docs/environment.md:48`): "If you export your own `CLAUDE_CODE_EFFORT_LEVEL` before running `qlaude`, your value wins over the config for that launch (`low/medium/xhigh/max` pass through, `high` maps to `xhigh`, empty or invalid values warn and fall back to the config)." No other file documents this (single-source rule).

- [x] **Step 5: Full gates on the tree**

Run:
```
sh tests/run_tests.sh
shellcheck -s sh --severity=style bin/qlaude tests/test_effort_env.sh
dash -n bin/qlaude && dash -n tests/test_effort_env.sh
sh tools/line_budget.sh          # bin/qlaude must still report 599/600
sh -c 'PAT=$(printf "b2%s|trail%s|ha%s|wig%s|turunen\.in|mermaid%s|ts\.net" "00" "openers" "lo" "olo" "-kitefin"); ! grep -rniE --exclude-dir=.git -- "$PAT" .; echo "hygiene rc=$?"'
```
Expected: suite all-PASS exit 0; gate commands exit 0; hygiene prints `hygiene rc=0`.

- [x] **Step 6: Commit, push, PR** — branch `feature/effort-env-respect` (from `main` `2abcb5c`), include spec + plan docs in the commit:

```
git checkout -b feature/effort-env-respect
git add bin/qlaude tests/test_effort_env.sh docs/environment.md \
    docs/superpowers/specs/2026-11-23-effort-env-respect-design.md \
    docs/superpowers/plans/2026-11-23-effort-env-respect-plan.md
git commit  # "fix(launch): respect a user-exported CLAUDE_CODE_EFFORT_LEVEL over the config effort" + session attribution line
git push -u origin feature/effort-env-respect
```

PR body: `Fixes #<pi-rukas issue>`, the RED-fail → GREEN-pass output of `sh tests/test_effort_env.sh` from before/after, gate summaries, and the session's 🤖 footer. Hygiene-grep the PR body text too. Then poll checks (`gh pr checks`) and squash-merge only on green, reporting the merge only from the tool output that proves it.

- [x] **Step 7: File the ticket via pi-rukas (before opening the PR, so `Fixes #N` is real)** — from the qlaude CWD: dry-run with the ticket context (`## Done when:` bullets mirroring the five Review Focus lines), read `reviewedDigest` from the JSON, then `--file --reviewed-digest` with the **byte-identical** context; verify with `gh issue view <N>` and quote the number in the PR. Exit 10 = duplicate/expired-digest: fresh dry-run and retry; never `--force` without the owner.
