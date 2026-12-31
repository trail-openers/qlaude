# Status — what has been verified, and where

[← Back to the README](../README.md)

This guide was verified November 2026 on Linux and macOS — one server,
one Qwen model: Claude Code 2.1.325 + vLLM 0.33, Anthropic route with bearer
auth, interactive mode and `-p` mode, tool use included. The installer,
wizard and self-test run in CI on both Linux and macOS runners against a
local stub (a fake server built for the tests, answering with canned
responses); the versions above are from a live OpenAI-compatible server.

A second server class, verified 2026-11-19 on Linux: Claude Code 2.1.327
with this launcher, `-p` mode end to end, against a single-machine
[llama-swap](https://github.com/mostlygeek/llama-swap) v273 fronting a
`llama-server` from a rolling ROCm toolbox container (llama.cpp b11577),
serving the MoE model `gemma-4-26b-a4b` on loopback. Read the fine print
before copying this shape: llama-swap answers the Anthropic route itself
by translating to OpenAI calls (first Anthropic-capable release: its
v175), so the engine never sees Anthropic JSON — and a model whose chat
template rejects the converted shape fails with HTTP 500 (another model
on the same host does exactly that). The engine build is a rolling image,
not a pinned one, and reasoning models spend part of every reply's token
budget on thinking, so very small `max_tokens` can return no text.

A third check, 2026-12-30 on Linux: the five `qlaude doctor` checks with
Claude Code 2.1.358 against a self-hosted vLLM serving a Mistral model that
thinks before it answers, at effort `medium`, `high` and `max`. All five
levels were accepted in direct requests to `/v1/messages`. The server's model
list carried no context limit; setup read the limit from the error to one
oversized request. Doctor and setup only, no long interactive session.

Auto mode: the suppression differential is verified November 2026 on the
CI-pinned CLI (2.1.325) against the local stub — the hard leg (the
"this session isn't eligible" notice must not appear under the
`CLAUDE_CODE_AUTO_MODE_SERVER=0` default; CI hard-fails if it does); the
notice-under-`on` leg is a soft CI warning, not a pass/fail. Explicitly
NOT verified: the 2027-02-16 cutover date and the post-cutover behavior of
`CLAUDE_CODE_AUTO_MODE_SERVER=0` — both are stated only in the Claude Code
terminal notice (unverified upstream); re-verification is scheduled (see
issue #111 and its dated cutover child). See [Auto mode](auto-mode.md).

`SYSTEM-PROMPT.md` (in this repo) is optional: the setup works fully
without it, and `QLAUDE_SYSTEM_PROMPT=off` leaves it out. It adds a few rules
against failures seen with several models inside Claude Code — see
[Behavior prompt](behavior-prompt.md).
