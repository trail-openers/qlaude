# Auto-mode cutover docs forward-fix — design

**Date:** 2026-12-16 · **Status:** under gate review · **Branch:** `feature/auto-mode-cutover-docs` (from `30d574d`)
**Research basis:** ultracode workflow `wf_d1d5b51e-eba` (6 agents: 3 researchers, designer, fact-checker, constitution-checker), refuter-corrected; all upstream citations are to `code.claude.com` docs pages fetched during that run.

## Intent and why

Claude Code's terminal notice says: starting **2027-02-16**, auto mode will
require server-side safety checks; `CLAUDE_CODE_AUTO_MODE_SERVER=0` will no
longer work; checked actions "ask you first or don't run"; suggested remedies
are Manual/Accept-edits mode or asking the gateway operator to pass the
checks through. Per that notice, qlaude's launcher default (`=0`) is the
setting that will stop suppressing the notice; several repo docs state —
without a date — that it prevents the notice entirely. Left alone, those claims go stale on the
day and become exactly the stale-claim bug class AGENTS.md sections 0 and 13 forbid.

This spec fixes the docs **now**, ~9 weeks early, and schedules the only
code question (what the launcher does at the cutover) as a dated ticket
verified against the CI-pinned CLI in cutover week — not guessed now.

## Goals

- No repo doc asserts, unqualified, that the qlaude default prevents the
  notice; every such sentence carries the date, attributed to the notice
  (not as confirmed upstream policy).
- A user who hits a post-cutover symptom finds, in `troubleshooting.md`, a
  row routing them to a working mode (`qlaude --permission-mode
  acceptEdits` / Manual) or the gateway opt-in, with no env-var literacy
  needed for the normal path.
- `docs/status.md` records what is and is not verified about auto mode.

## Non-goals

- No launcher behavior change (the `=0` export at `bin/qlaude:532` and
  mirror `:266` stays exactly as is — it still works today).
- No `.github/` edits (owner-reserved; the soft `=on` CI leg stays as is).
- No claims about what the gateway that serves this repo does — public text
  says "a live gateway" only.
- No version-sniffing or version-gated export (fails the AGENTS.md section 10 pre-creation
  challenge unless cutover-week verification shows a real user-visible
  difference).

## Anti-goals

- qlaude becoming worse than stock before upstream forces anything (kills
  removing `=0` now — Option D).
- The docs becoming a second source of truth for upstream policy the repo
  cannot verify.

## Approaches considered (owner chose A+B, C scheduled, D held)

| | Change | Tradeoff | Disposition |
|---|---|---|---|
| **A** | Docs forward-fix now, no launcher change | Zero behavioral risk; users who never re-run the installer see none of it | **Chosen core** |
| **B** | Gateway pass-through guidance, link-only (no forked checklist) | Helps only the minority whose gateway terminates at a Claude model | **Folded into A**, link-only form |
| **C** | Cutover-week verification + launcher decision, from a dated pi-rukas ticket | Code keyed only to verified behavior; version-gating likely unnecessary | **Scheduled** |
| **D** | Remove the `=0` export now | 9-week regression for every user on an unverified date; forces owner-only `ci.yml` edit now | **Held** — post-cutover decision from C's findings |

## Design — the edits (canonical homes only, AGENTS.md section 15 single-source)

All edits are prose in existing files; the date caveat lives **once**, in
`docs/auto-mode.md`, which the READMEs already link. No README restates it.

1. **`docs/auto-mode.md`** (59 lines, budget 400-class free docs):
   - `:23-28` — the suppression paragraph becomes dated-and-attributed:
     through 2027-02-15 (per the Claude Code terminal notice; the date and
     the "`=0` won't work" behavior are stated only in the notice — no
     changelog or docs page confirms them), the `=0` export keeps the
     "isn't eligible" notice away. State precisely what CI enforces: the
     no-notice-under-`=0` leg is a hard CI assertion; the notice-under-`=on`
     leg is a soft warning — replacing the blanket "CI-enforced
     differential" wording (fact-checker correction: only one leg is hard).
   - `:49-51` — "with qlaude's default it does not appear at all" gets the
     same through-2027-02-15 attribution (short link-style pointer to the
     paragraph above, not a restatement of the sourcing).
   - New post-cutover paragraph (notice-attributed, per fact-checker
     verdicts — no invented "once per session" or "press Enter" cadence
     claims): after the date, `=0` is expected to stop suppressing (ignored
     vs error unconfirmed); the fallback is Claude Code's own classifier
     calls, billed as ordinary tokens and served by your model thanks to the
     classifier exports at `bin/qlaude:528-531` (the two classifier-model
     exports specifically on `:530`); and if the fallback is unavailable,
     checked actions "ask you first or don't run" (quoted from the notice).
   - New "living with the check" subsection naming the two notice-suggested
     working modes as copy-pasteable commands: `qlaude --permission-mode
     acceptEdits` and `qlaude --permission-mode default` (Manual — prompts
     per action). Verified reachable: `cmd_launch` ends `exec "$_abs" …
     "$@"` at `bin/qlaude:548`/`:551` and unknown flags route through
     `cmd_launch` (`:588`), so any CLI flag passes through verbatim (I4
     rule). Do NOT mention `bypassPermissions` — off product voice.
2. **`docs/troubleshooting.md`** (18 lines):
   - `:16` row: "The qlaude launcher normally prevents it entirely" →
     "…prevents it on current versions through 2027-02-15 (see
     [Auto mode](auto-mode.md))" — one clause, no sourcing restatement.
   - New row: symptom `Auto mode can't check actions in this session, so
     this one needs your approval` → cause: post-cutover auto mode cannot
     verify the action (server check unavailable and the built-in fallback
     not offered) → fix: `qlaude --permission-mode acceptEdits` (or Manual),
     or `QLAUDE_AUTO_MODE_SERVER=on` behind a live gateway implementing the
     [pass-through contract](https://code.claude.com/docs/en/auto-mode-classifier-billing),
     linking auto-mode.md. Quoted symptom text attributed to the notice
     until cutover-week verification confirms it.
3. **`docs/gateways.md`** (26 lines): `:23-26` already carries the
   forward-beta+safeguards rule pointing at auto-mode.md — keep; append one
   conditional sentence: `on` silences the notice only when the gateway
   actually forwards the pair AND the route terminates at a Claude model
   where the checks have rolled out (fact-checker: the switch alone does
   not); link auto-mode.md, no forked checklist (constitution refuter:
   canonical contract prose stays in auto-mode.md).
4. **`docs/status.md`** (28 lines): add an auto-mode verified-claims entry:
   differential verified November 2026 on the CI-pinned CLI (2.1.325)
   against the local stub — hard leg only, with the soft-leg caveat; and an
   explicit **not-verified** entry: the 2027-02-16 date and post-cutover
   behavior (notice-sourced), so status.md carries the honesty the rest of
   the docs lean on.
5. **`docs/environment.md`** (70 lines): the `QLAUDE_AUTO_MODE_SERVER` row
   keeps its neutral guidance + official-docs link (constitution refuter:
   no dated upstream claim in the canonical table); it already links
   auto-mode.md for the model-role row — extend the `on` row's tail to say
   "post-cutover guidance: [Auto mode](auto-mode.md)" only, a pointer.
6. **READMEs untouched** — `docs/README.md:20-21` and `README.md:156-158`
   "why the launcher exports `=0`" framing is neutral already; a date caveat
   in two READMEs would fork the claim (constitution refuter, AGENTS.md section 15).

## C — scheduled work (pi-rukas tickets, no code now)

- **Ticket 1 (A+B tracking):** the docs forward-fix itself, filed before
  work starts (AGENTS.md section 17: no work without a read issue).
- **Ticket 2 (dated, 2027-02-16 ± 1 week):** offline verification on the
  CI-pinned CLI against `tests/stub_server.py`: does `=0` still suppress
  (hard leg), does the built-in fallback survive behind a stripping stub,
  do checked actions prompt-or-deny; upgrade the soft `=on` CI leg (owner
  commit, `.github` reserved); then the owner picks keep-no-op (the expected
  default if, as the notice implies, `=0` is simply ignored post-cutover —
  pending verification) /
  version-gate / remove for the export. Cap headroom is no longer a
  constraint: `CAP_BIN_QLAUDE=800` (owner ruling 2026-12-14,
  noni `line-budget-cap-raise`, merged `30d574d`) with `bin/qlaude` at 600.

## Requirements → acceptance → test (traceability)

| ID | Requirement | Acceptance (PASS clause) | Verify |
|---|---|---|---|
| R-1 | Every doc sentence claiming the `=0` default prevents the notice is date-caveated and notice-attributed | `grep -n "isn't eligible" docs/auto-mode.md docs/troubleshooting.md` — every hit's surrounding claim carries "2027-02-15" or points at the caveated paragraph (design-record dirs are out of scope; the spec itself quotes the notice) | grep + review |
| R-2 | The "CI-enforced differential" wording matches what CI does | `grep -n "CI-enforced" docs/auto-mode.md` empty; hard no-notice leg + soft `=on` leg stated separately | grep |
| R-3 | Post-cutover paragraph makes no unverified behavioral claim | `grep -n "once per session\|press Enter" docs/auto-mode.md` empty; behavior sentences carry "per the … notice" or "expected"/"unconfirmed" | grep |
| R-4 | acceptEdits + Manual named as copy-pasteable qlaude invocations | `grep -n "permission-mode acceptEdits" docs/auto-mode.md docs/troubleshooting.md` and `grep -n "permission-mode default" docs/auto-mode.md` non-empty | grep |
| R-5 | No `bypassPermissions` mention in any user doc | `grep -rn bypassPermissions README.md docs --exclude-dir=superpowers` empty (design records under docs/superpowers/ are exempt — they discuss why it is excluded) | grep |
| R-6 | troubleshooting gains the post-cutover row, table-shaped, privacy-safe | row exists, links auto-mode.md, no hostnames | grep + hygiene grep |
| R-7 | status.md records verified (hard-leg differential) and NOT verified (date, post-cutover behavior) | both entries present with dates | read |
| R-8 | gateways.md gets the conditional-`on` sentence only; contract prose not forked | diff touches ≤2 lines in :23-26 region; no beta-string checklist | diff review |
| R-9 | READMEs and environment.md carry no dated upstream-policy claim | `grep -n 2027 docs/README.md README.md docs/environment.md` empty | grep |
| R-10 | Launcher, tests, ci.yml untouched | `git diff --name-only 30d574d` + `git ls-files --others --exclude-standard` together list only the 5 target docs + this spec/plan (base pinned to the branch base `30d574d`, not a bare `git diff` which is empty after commit) | diff |
| R-11 | C ticket (cutover-week verification) filed via pi-rukas with the offline-verification protocol as `Done when:` bullets | issue exists, body hygiene-clean, digest trail in ledger | driver output |
| R-11b | Ticket 1 (this docs work) filed via pi-rukas and read before any edit starts (AGENTS.md section 17) | issue exists and is read; digest trail in ledger; no edit predates it | driver output + ledger |
| R-12 | environment.md's `QLAUDE_AUTO_MODE_SERVER` row gains a post-cutover pointer to auto-mode.md and no dated claim | `grep -n "auto-mode.md" docs/environment.md` shows the on-row pointer; R-9 grep stays empty on that file | grep |

## Constraints (constitution recap)

POSIX sh untouched (no script edits); offline-only tests (none added —
stub-differential test work goes to Ticket 2); hygiene grep before push;
docs carry no hostnames ("a live gateway"); commits Conventional +
attribution trailer; squash-merge only; `.github/` untouched.

## Open questions (all RESOLVED — owner rulings 2026-12-16)

| # | Question | Ruling |
|---|---|---|
| O-1 | How assertively may docs state 2027-02-16? | RESOLVED: attribute to the terminal notice and label unverified upstream (owner picked "Attribute to notice") |
| O-2 | Does qlaude's voice endorse pointing users at Anthropic-terminating gateway routes as the auto-mode remedy? | RESOLVED: conditional mention only — "behind a live gateway that already forwards the checks to a Claude model" — owner first asked "are we saying we cannot keep qlaude working without calling Anthropic?", was answered no (normal path never calls Anthropic; classifier pinned to the user's model), then chose "Conditional mention" |

## What is left to the builder

Exact prose within the pinned bounds above; test-grep commands for R-1..R-10;
the pi-rukas descriptors. All in the plan at
`docs/superpowers/plans/2026-12-16-auto-mode-cutover-docs-plan.md`.
