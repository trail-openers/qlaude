# Auto-mode cutover docs forward-fix — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (this run uses it) — ledger at `.superpowers/sdd/2026-12-16-auto-mode-cutover-docs/progress.md`, one `task-start`/`task-done` pair per task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Date-caveat every qlaude doc claim about the auto-mode billing notice for the 2027-02-16 cutover, add the post-cutover troubleshooting path, and file the dated cutover-week verification ticket — docs only, launcher untouched.

**Architecture:** Five existing docs get pinned prose edits; the date caveat lives once in `docs/auto-mode.md` and everything else links to it (single-source rule). Two pi-rukas tickets: tracking (pre-work) and cutover-week (dated). No code, tests, or `.github/` changes.

**Tech Stack:** markdown; `/bin/sh` gates; pi-rukas headless driver.

**Spec:** `docs/superpowers/specs/2026-12-16-auto-mode-cutover-docs-design.md` (gated: builder-check GO-WITH-FIXES + claims-audit SOUND-WITH-FIXES, both folded; checker CLEAN at `7b520a4`). Spec's R-1..R-12 are the acceptance contract; this plan's greps implement them.

## Global Constraints

- Branch `feature/auto-mode-cutover-docs`; never push main; squash-merge only; no force-push.
- Commits: Conventional Commits, end with `Co-Authored-By: Claude Code <noreply@anthropic.com>`. No `Fixes #N` in commit messages (PR body only).
- No file under `bin/`, `tests/`, `install.sh`, `.github/` may change (R-10). `docs/environment.md` edits must keep the `QLAUDE_AUTO_MODE_SERVER` row containing that exact token (CI A6 gate) and must not add `ANTHROPIC_*`/`CLAUDE_CODE_*` to the `### Installer coordinates` section (`tests/test_docs_coords.sh` pins).
- Every relative markdown link added must resolve (`tests/test_docs_coords.sh`).
- Before any push: split-word hygiene grep rc=1 (clean): `PAT=$(printf 'b2%s|trail%s|ha%s|wig%s|turunen\.in|mermaid%s|ts\.net' '00' 'openers' 'lo' 'olo' '-kitefin'); git grep -niE "$PAT"`. Public text says "a live gateway" only.
- Date phrasing is pinned verbatim: `through 2027-02-15` / `per the Claude Code terminal notice` / `unverified upstream`. Never state the cutover as confirmed policy; never write "once per session" or "press Enter"; never mention `bypassPermissions` in user docs.
- Owner rulings (noni `2026-12-16-auto-mode-docs-voice`): attribute-to-notice; conditional gateway mention only.

## Review Focus

1. **User runs `QLAUDE_AUTO_MODE_SERVER=on` behind a gateway that strips the pair** — docs must NOT promise silence unconditionally; the `on` sentence must name both conditions (forwards the pair AND terminates at a Claude model). → Task 4 R-8 grep + review.
2. **`=0` errors instead of being ignored post-cutover** — no doc may assert post-cutover no-op as fact; only "expected … per the notice … unconfirmed". → Task 2 R-3 grep + review.
3. **A new markdown row carries a dead link** — every added link must resolve. → Tasks 3/5 `test_docs_coords.sh` green.
4. **A new public row leaks the gateway hostname class.** → Task 7 hygiene grep rc=1.
5. **An environment.md row edit drops the export-name token** (breaks CI A6) or duplicates launch vars into the installer section (breaks docs-coords). → Task 5 pins token presence + full suite green.

---

### Task 1: File and read the tracking ticket (Ticket 1)

**Files:**
- Ledger only; produced artifact is the public issue.

**Interfaces:**
- Produces: Ticket 1 issue number `<T1>` — Task 8's PR body cites it.

- [ ] **Step 1: Confirm the detached dry-run finished.** Run: `cat .superpowers/sdd/2026-12-16-auto-mode-cutover-docs/dry1.rc` → expect `0`. Read `.superpowers/sdd/2026-12-16-auto-mode-cutover-docs/dry1.json` → note `reviewedDigest`, read `body` in full. If rc≠0 or digest absent, re-run `sh .superpowers/sdd/2026-12-16-auto-mode-cutover-docs/launch-dry1.sh` detached and wait for completion.
- [ ] **Step 2: Review the body.** It must match the spec's scope (5 docs, no launcher change, notice attribution, conditional gateway wording, no hostnames). If the drafted body lost any of that, fix `bodies/autodocs-ticket1-context.md` and re-run Step 1 (new digest).
- [ ] **Step 3: File.** Run (same working tree, byte-identical context): `"$HOME/projects/pi-rukas/bin/pi-rukas-headless" plan "<same descriptor verbatim>" --file --reviewed-digest <digest> --context "<context verbatim>" --json` → expect exit 0 and `"filed": true`. Record issue number as `<T1>` in the ledger with the digest.
- [ ] **Step 4: Read the issue** (`gh issue view <T1> --repo trail-openers/qlaude --comments`). Ledger line: read timestamp. (AGENTS.md section 17: no edits before this line.)

### Task 2: `docs/auto-mode.md` — dated suppression, precise CI wording, post-cutover paragraph, working modes

**Files:**
- Modify: `docs/auto-mode.md` (59 lines)

**Interfaces:**
- Consumes: R-1..R-4 of the spec. Produces: the single caveated paragraph all other files link to.

- [ ] **Step 1 (RED): run and record the failing pins.** `grep -n "CI-enforced" docs/auto-mode.md` → expect the :28 hit (R-2 must end empty). `grep -n "permission-mode acceptEdits" docs/auto-mode.md` → expect empty (R-4 must end non-empty).
- [ ] **Step 2: rewrite :23-28 paragraph.** Keep the substance; the suppression sentence gains `through 2027-02-15 (per the Claude Code terminal notice — the date and the "`=0" won't work" behavior are stated only in that notice, unverified upstream)`. Replace the parenthetical `(CI-enforced differential)` and its lead-in with the precise statement: the CI hard-fails if the notice appears under the `=0` default; the notice-under-`on` presence leg is a soft warning. Keep the "Verified November 2026 against the CI-pinned CLI" claim scoped to exactly that hard leg.
- [ ] **Step 3: caveat :49-51.** The `claude -p` paragraph's "with qlaude's default it does not appear at all" becomes "…does not appear (through 2027-02-15; see above)".
- [ ] **Step 4: append post-cutover paragraph + working-modes subsection.** Content per spec Design item 1: expected to stop suppressing per the notice, ignored-vs-error unconfirmed; fallback classifier calls billed as ordinary tokens, served by your model via the classifier exports (`bin/qlaude:528-531`, the two model exports on `:530`); if no fallback is offered, checked actions `ask you first or don't run` (quoted, notice-attributed). Then a `### Living with the check` subsection naming the two notice-suggested modes copy-pasteably: `qlaude --permission-mode acceptEdits` and `qlaude --permission-mode default` (Manual — prompts per action). No `bypassPermissions`. No cadence/Enter claims.
- [ ] **Step 5 (GREEN): re-run Step 1 greps** → `CI-enforced` empty; `permission-mode acceptEdits` present. R-3: `grep -n "once per session\|press Enter" docs/auto-mode.md` empty. R-5: `grep -rn bypassPermissions README.md docs --exclude-dir=superpowers` empty. `sh tests/run_tests.sh 2>&1 | tail -3` → `ALL SUITES PASS`.
- [ ] **Step 6: Commit** `docs(auto-mode): date-caveat the =0 suppression story for the 2027-02-16 cutover` (+attribution trailer).

### Task 3: `docs/troubleshooting.md` — row :16 caveat + new post-cutover row

**Files:**
- Modify: `docs/troubleshooting.md` (18 lines)

- [ ] **Step 1 (RED):** `grep -c "prevents it entirely" docs/troubleshooting.md` → expect 1; `grep -c "can't check actions in this session" docs/troubleshooting.md` → expect 0.
- [ ] **Step 2:** In row :16 replace `The qlaude launcher normally prevents it entirely.` with `Current launcher versions prevent it through 2027-02-15 (see [Auto mode](auto-mode.md)).` — one clause, no re-sourcing.
- [ ] **Step 3:** Append one table row: symptom `Auto mode can't check actions in this session, so this one needs your approval` (quoted from the Claude Code terminal notice) → cause: post-2027-02-15 auto mode cannot verify the action (server check unavailable and the built-in fallback not offered) → fix: `qlaude --permission-mode acceptEdits` (or `--permission-mode default` for Manual); optionally `QLAUDE_AUTO_MODE_SERVER=on` behind a live gateway implementing the [pass-through contract](auto-mode.md). Table stays 3-column markdown-valid.
- [ ] **Step 4 (GREEN):** Step-1 greps flip to 0/1; `sh tests/run_tests.sh 2>&1 | tail -3` → ALL SUITES PASS (links resolve via docs-coords).
- [ ] **Step 5: Commit** `docs(troubleshooting): route the post-cutover auto-mode prompt to a working mode` (+trailer).

### Task 4: `docs/gateways.md` — conditional `on` sentence (owner ruling)

**Files:**
- Modify: `docs/gateways.md:23-26`

- [ ] **Step 1 (RED):** `grep -c "terminates at a Claude model" docs/gateways.md` → 0.
- [ ] **Step 2:** Append to the existing :23-26 sentence (≤2 lines added, no checklist, no beta-string fork): `on` silences the notice only when the gateway forwards the beta+safeguards pair **and** the route terminates at a Claude model where the checks have rolled out — otherwise you keep the notice and the local fallback; see [Auto mode](auto-mode.md).
- [ ] **Step 3 (GREEN):** grep flips to ≥1; suite green.
- [ ] **Step 4: Commit** `docs(gateways): condition the on-switch promise on real pass-through` (+trailer).

### Task 5: `docs/environment.md` — pointer on the `on` row only

**Files:**
- Modify: `docs/environment.md` (`QLAUDE_AUTO_MODE_SERVER` row, single cell tail)

- [ ] **Step 1 (RED):** `grep -n "QLAUDE_AUTO_MODE_SERVER" docs/environment.md | grep -c "auto-mode.md"` → 0 for that row's tail pointer.
- [ ] **Step 2:** Append to that row's last cell: ` Post-cutover guidance: [Auto mode](auto-mode.md).` Nothing else in the file; the row keeps the exact token `QLAUDE_AUTO_MODE_SERVER` (A6) and no `2027` anywhere in the file (R-9).
- [ ] **Step 3 (GREEN):** pointer grep ≥1; `grep -n 2027 docs/environment.md docs/README.md README.md` empty (R-9); suite green incl. docs-coords + A6-relevant `test_docs_coords.sh`.
- [ ] **Step 4: Commit** `docs(environment): point the on-row at the cutover guidance` (+trailer).

### Task 6: `docs/status.md` — verified / NOT-verified auto-mode entries

**Files:**
- Modify: `docs/status.md` (28 lines)

- [ ] **Step 1 (RED):** `grep -ci "auto mode" docs/status.md` → expect 0.
- [ ] **Step 2:** Add one paragraph: auto-mode differential verified November 2026 on the CI-pinned CLI (2.1.325) against the local stub — the hard no-notice-under-`=0` leg (the `=on` presence leg is a soft CI warning, not a pass/fail). Plus an explicit NOT-verified line: the 2027-02-16 date and post-cutover behavior of `CLAUDE_CODE_AUTO_MODE_SERVER=0` are stated only in the Claude Code terminal notice; re-verification is scheduled (see the dated tracking issue `<T1>` / its cutover child).
- [ ] **Step 3 (GREEN):** grep ≥1 both entries; suite green.
- [ ] **Step 4: Commit** `docs(status): record what is and is not verified about auto mode` (+trailer).

### Task 7: Full gates on the final tree

- [ ] **Step 1:** `sh tools/line_budget.sh` rc=0; `sh tests/run_tests.sh` → ALL SUITES PASS; `shellcheck -s sh --severity=style tools/line_budget.sh` untouched-file sanity (no script changed — expect no diffs in `git diff --name-only 30d574d` beyond the 5 docs + spec + plan; R-10).
- [ ] **Step 2:** Hygiene grep (Global Constraints) rc=1; `git ls-files | grep -i noni` empty.
- [ ] **Step 3:** Record every command + rc in the ledger `Ship` section with the final tree SHA.

### Task 8: Cutover-week ticket (Ticket 2), PR, merge

- [ ] **Step 1: File Ticket 2 via the driver** — descriptor: `2027-02-16 auto-mode cutover: verify =0 behavior offline on the CI-pinned CLI and decide the launcher path`; context = spec section "C — scheduled work" verbatim plus the `Done when:` bullets: stub probe shows `=0` still suppresses or the notice appears and is recorded; the built-in fallback survives behind a stripping stub (logged request count) or its absence is recorded; checked actions prompt-or-deny behavior recorded; owner ruling keep-no-op/version-gate/remove recorded; the soft `=on` CI leg upgraded (owner commit). Dry-run → digest → file with byte-identical context. Record `<T2>` + digest in the ledger.
- [ ] **Step 2: PR body** to `/tmp/qlt/pr-autodocs-body.md`: what/why (notice, notice-attributed), verification list (commands + rc), links `<T1>`/`<T2>` (and `Fixes <T1>` — PR body only), end with the 🤖 footer. `gh pr create --repo trail-openers/qlaude --base main --head feature/auto-mode-cutover-docs --title "docs(auto-mode): forward-fix the docs for the 2027-02-16 server-checks cutover" --body-file …` → report URL.
- [ ] **Step 3: Watch CI** (background until-loop on `gh pr checks <PR>`), squash-merge on all-pass, verify `state=MERGED` + mergeCommit same message. Record in ledger; `noni` nothing (no new rulings); tick host TODO if any was opened.

## Self-review notes

- Spec coverage: R-1..R-4→T2, R-1..R-3(also)→T3, R-8→T4, R-9/R-12→T5, R-7→T6, R-10/R-1..R-9 final→T7, R-11→T8, R-11b→T1. R-5 spans T2 (write rule) + T7 (final grep). No orphan requirement.
- Interfaces: `<T1>` T1→T6/T8; `<T2>` T8; pinned strings shared across tasks listed in Global Constraints.
- No step decides two things; prose is pinned by the spec's Design section and the quoted strings above.
