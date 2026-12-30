# Model-neutral qlaude — plan

**Spec:** `docs/superpowers/specs/2026-12-30-model-neutral-design.md`
Issues: #117 (own PR, first), #118. Every step: failing test, code, all
AGENTS.md section 1 gates, one PR per issue.

## Task 1 — self-test (#117)

- `tests/test_gauntlet_thinking.sh`: text after thinking passes; thinking-only
  passes and says so; neither block fails with exit 3; `PASS 4 info`.
- `step1_messages`: 1024 output tokens, 120 s total, 10 s to connect.

## Task 2 — effort (#118)

- Setup, launch and probe accept all five levels unchanged; the tests that pin
  the old mapping are inverted, not deleted.
- `step2_claude` names a rejected effort and `qlaude setup --effort`.

## Task 3 — context window (#118)

- `probe_models` returns the body; `model_ids` and `model_limit <id>` read it.
- `probe_limit <endpoint> <model> <token>` sends the oversized request.
- `tests/test_setup_limits.sh`: reported, from the error, neither, changed
  model, unchanged model, `-y` in each case, value above the limit.

## Task 4 — behavior prompt (#118)

- `prompt_path`: used by launch, doctor and config. `tests/test_system_prompt.sh`:
  unset, `off`, absolute path, missing file, relative path refused, kept by setup.

## Task 5 — prose (#118)

- `SYSTEM-PROMPT.md`, README, environment, behavior-prompt, server-checklist,
  troubleshooting, prerequisites, status; checksum in the same commit.

## Review focus

- A model id that is a prefix of another id must not take its limit.
- A server that answers the oversized request, or never replies.
- A limit reported as 0 or as text.
- A saved effort or context value from before this change.
- macOS `sed`, `awk`, `tr` and `grep`.
