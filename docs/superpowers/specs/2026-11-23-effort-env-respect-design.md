# Design: launcher respects a user-exported CLAUDE_CODE_EFFORT_LEVEL

Date: 2026-11-23. Status: approved by owner in-session ("Let's do it").

## Intent and why

Owner report: "it seems to be not possible for me to set reasoning to
xhigh" (their preferred setting for their custom model; the server
accepts `low|medium|xhigh`). A wire-capture spike (offline stand-in
server, never a live endpoint) proved: claude does send
`output_config.effort` for custom model ids, and qlaude's unconditional
`export CLAUDE_CODE_EFFORT_LEVEL="$QLAUDE_EFFORT"` in `cmd_launch`
outranks every user lever — per Claude Code's documented precedence the
env var beats the in-session `/effort` pick, `--effort`, and settings.
The only working path today is re-running the setup wizard, which makes
a per-session (or shell-profile) choice impossible.

## Goals

- `CLAUDE_CODE_EFFORT_LEVEL=<valid> qlaude …` (or an exported value)
  wins over `config.env`'s effort for that launch.
- Invalid user values warn (plain language, names the valid set) and
  fall back to the config effort — never silently, never to claude's
  model default.
- Exported `high` maps to `xhigh` with the existing server-enum note
  (a user value must not 400 the server).
- Empty equals unset (owner ruling 2026-11-18, same semantics as
  NO_COLOR).

## Non-goals

- No new qlaude options (no `qlaude --effort`): claude owns the
  concept; we stop squashing, we do not duplicate.
- No change to the setup wizard, its `Enter = medium` default, or
  `config_parse` (pure loader, pinned).
- No change to `_probe_claude` (it scrubs `CLAUDE_CODE_*` for isolation
  and must keep testing the config path; the effort value does not
  affect server compatibility).
- README unchanged (single-source rule): the override is documented on
  the canonical `docs/environment.md` row.

## Anti-goals

- The launcher must not become the thing people debug: no argv
  inspection (invariant I4/C4 — `cmd_launch` still never looks at
  positional parameters; exec-source pins stay green).
- No new lines available: `bin/qlaude` is at 599/600 (ratchet-only
  gate), so the implementation is net-zero physical lines.

## Approaches considered

1. **Respect the user's exported env var** (chosen; owner-approved).
   Smallest change, consistent with the constitution's
   "QLAUDE_* / plain env must always bypass qlaude" philosophy.
2. A first-class `qlaude --effort <level>` consumed by dispatch —
   rejected: duplicates a claude-owned flag, adds option surface in v1
   scope discipline.
3. Docs-only (document the wizard path) — rejected: leaves the actual
   complaint (per-session control) unfixed.

## Decided by owner

- Approach 1 plus one sentence on the canonical environment-doc row.

## Left to the builder (this document records the calls)

- Validation lives in `cmd_launch` beside the existing `high→xhigh`
  mapping (same physical line, statements appended before the line's
  trailing comment); the export site gains a
  `${CLAUDE_CODE_EFFORT_LEVEL:-$QLAUDE_EFFORT}` parameter expansion.
- Warning goes to stderr via `err` (launch chatter convention).
- New tests go in `tests/test_effort_env.sh` (a new auto-discovered
  file; `tests/test_launch.sh` is at 395/400).
