# Account-dialog default-off — short design (small change)

**Status:** owner-approved 2026-12-10 ("Let's go with your pick") — the pick was
option 1 below. Implements the host-side TODO item #92.

## Intent and why

Claude Code 2.1.339 added a resume consent prompt: when a session's transcript
records a claude.ai account as its owner and you then resume it under an API
token, the terminal stops with "This session belongs to another account" and
offers no way forward. Any qlaude session that was ever opened once under a
claude.ai login (even zero prompts typed) gets that stamp, so real users are
locked out of `qlaude --resume`; the only workaround known to users is pinning
Claude Code to 2.1.337, which is not sustainable.

Verified offline (no token-bearing endpoint; fake credentials, local stub): the
block reproduces on 2.1.339/2.1.340/2.1.341 and
`CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1` removes it on all three. The variable
and the prompt shipped together in 2.1.339 (upstream changelog and issue
#113656; maintainer-confirmed, issue closed as fixed).

## Goals

- `qlaude`/`qlaude --resume` just works again on >= 2.1.339, zero env-var
  literacy, matching the standing "very easy and low friction" bar.
- The check stays recoverable per launch: a user-exported
  `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=0` re-enables the prompt.

## Non-goals

- Rewriting or un-stamping `session-owner` transcript lines (not ours to
  touch another product's data).
- Multi-account policy, org checks, or anything beyond this one prompt.

## Anti-goals

- Silencing other consent prompts or safety gates — only this one variable.
- Removing the plain-`claude` bypass: people who want stock Claude Code
  behaviour run plain `claude` with the documented env table.

## Constraints

- bin/qlaude one file, hard cap 600 lines (ratchet-only); POSIX sh;
  shellcheck `-s sh --severity=style` and `dash -n` exit 0; tests offline
  only; the new export must join the `QLAUDE_EXPORTS` contract constant
  (A6) and therefore must be documented in docs/environment.md (single
  source); no `.github/` edits (owner-reserved).

## Approaches considered

1. **Default-on in the launcher** (chosen, owner-approved): `cmd_launch`
   exports `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG="${CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG:-1}"`.
   Running `qlaude --resume` already states where the conversation should go;
   this restores the pre-2.1.339 behaviour for qlaude-managed launches while a
   user export of `0` brings the prompt back for that launch.
2. Opt-in config key (`QLAUDE_ACCOUNT_DIALOG_OFF=1`): keeps the check by
   default, but pushes the grief onto every user who hits the block and adds
   a config knob for a problem the launcher can see is one-sided.
3. Document only: zero code, but every user must discover and carry the
   export themselves — exactly the env-var literacy qlaude exists to remove.

Why 1 despite the privacy argument (the prompt also prevents claude.ai-owned
history silently reaching your self-hosted endpoint): the launcher is already
the place that unconditionally points all traffic at the user's own endpoint;
"resume under my token" is an explicit user action naming its destination.
The reverse direction (qlaude history opened under claude.ai) is unaffected —
that path never goes through `cmd_launch`.

## Build (decided)

- One export line in `cmd_launch` beside the other unconditional exports,
  taking bin/qlaude to exactly 600 lines; the name appended to
  `QLAUDE_EXPORTS` (string edit, no line cost).
- Empty export equals unset (owner ruling 2026-11-18, same reading as
  NO_COLOR/`CLAUDE_CODE_EFFORT_LEVEL`): `${VAR:-1}` gives this for free.
- Not added to the `QLAUDE_DEBUG=env` print block — that block prints the
  ten pinned contract names; behaviour defaults like `CLAUDE_CODE_AUTO_MODE_SERVER`
  are deliberately not listed there, and the existing count-10 pin in
  `tests/test_launch.sh` must stay untouched.
- New suite `tests/test_account_dialog.sh` (stand-in claude harness): default
  reaches the child; user `0` wins; user `1` passes through; empty equals
  unset; contract-constant pin (anti-vacuous for A6).
