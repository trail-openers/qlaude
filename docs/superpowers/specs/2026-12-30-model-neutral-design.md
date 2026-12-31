# Model-neutral qlaude — short design

**Status:** owner go-ahead 2026-12-30 (approach A; issues #117 and #118).
Replaces the effort and context rows of REV-2 §0, §5.2 and §5.4.

## Intent and why

qlaude is offered as a launcher for any Anthropic-compatible server, but it
carried rules that are true for one model family only. On another model the
wizard saved half of the real context window, hid two effort levels and
rewrote a third. A model name proves nothing either: the case that started
this was one model served under another model's name.

## Goals

- No model-specific value or rule in the launcher, the behavior prompt or the
  user docs, except where the docs record what was tested.
- Setup learns limits from the server, not from the model's name.

## Non-goals and anti-goals

- No per-model profiles or name matching; no server management.
- Never guess a context window in an interview. Never edit a user's own
  prompt file.

## Approaches considered

1. **Neutral launcher that asks the server** (chosen).
2. **Profiles per model family:** best defaults for known models, but stale
   with every release, and wrong when a name is an alias.
3. **Wording only:** leaves the wrong effort and context behaviour.

## Behaviour (decided)

- **Effort:** `low`, `medium`, `high`, `xhigh`, `max`, sent unchanged. Default
  `medium`. If a model rejects a level, check 2 says so and names the fix. A
  server that needs a mapping has its own (vLLM `--reasoning-effort-map`).
- **Context window**, first match wins: the user's `--context` or
  `QLAUDE_CONTEXT_TOKENS`; the limit in `/v1/models`; the limit named in the
  error to one request for 10,000,000 output tokens; the saved value, if model
  and endpoint are unchanged; the question, without a default.
- The oversized request is sent only when nothing else answers, once per
  setup, never with a saved value under `-y`. A server that accepts it just
  answers "say OK"; that can cost some output tokens.
- **A changed model or endpoint** drops the saved context window and effort.
- **`-y`** keeps saved values when nothing changed. Otherwise, if no limit is
  reported, it saves nothing and asks for `--context`: no guessed number. An
  unchanged config without a saved window keeps the launcher's 262144 default,
  with a warning, so that an installer update never breaks it.
- **Behavior prompt:** `QLAUDE_SYSTEM_PROMPT` (config.env or environment) is
  unset for the shipped file, `off` for none, or an absolute path. Setup keeps
  this key and `QLAUDE_AUTO_MODE_SERVER` when it rewrites `config.env`.
- The shipped prompt states no fact about who hosts the model, and drops the
  permission rules that the harness already owns.

## Left to the builder

Wording of prompts and notes; how the JSON is read without `jq`.
