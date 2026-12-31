# Server-side checklist (vLLM)

[← Back to the README](../README.md)

- `--enable-auto-tool-choice --tool-call-parser <parser>` — tells vLLM how to
  read this model family's tool-call syntax; the parser must match the model.
  [vLLM's tool-calling docs](https://docs.vllm.ai/en/latest/features/tool_calling/)
  list one per family — for example `mistral`, `llama3_json`, `deepseek_v31`,
  `glm47`, `kimi_k2`, `openai` (gpt-oss), `hermes` and `qwen3_xml`. Start from the
  model's own card (its documentation page, e.g. on Hugging Face) and confirm
  the name exists in the docs of the vLLM version you run. Without a parser,
  tool calls come back as ordinary text and the agent does nothing useful.
- `--reasoning-parser <parser>` — the same idea for models that think before
  they answer; the
  [reasoning docs](https://docs.vllm.ai/en/latest/features/reasoning_outputs/)
  list the names.
- `--reasoning-effort-map` — only if your model's chat template knows fewer
  effort levels than `low/medium/high/xhigh/max`. qlaude sends the level you
  chose unchanged; this flag rewrites it on the server, for example
  `'{"medium": "low", "xhigh": "max"}'` for a model that knows only `low`,
  `high` and `max`.
- `--served-model-name <your-model-name>` must exactly match
  `ANTHROPIC_MODEL`. The name must not contain `/`.
- `--max-model-len` sets the context window your server accepts. `qlaude
  setup` reads it from the server and offers it; the saved value must never
  be higher (why:
  [How it works](how-it-works.md), point 2).
- Anthropic offers **server-side tools** (for example WebSearch), executed
  by Anthropic's API; vLLM does not implement them and returns HTTP 400.
  You hit this when a prompt asks Claude to search the web — the error names
  the server tool. Deny the `WebSearch` tool (set `WebSearch: never` in your
  [Claude Code settings](https://code.claude.com/docs/en/settings)) and use a
  [Model Context Protocol (MCP)](https://modelcontextprotocol.io) search
  server instead ([Claude Code MCP docs](https://code.claude.com/docs/en/mcp)).
- `GET /v1/models` returns the OpenAI format only, and that is fine:
  [Anthropic's gateway protocol](https://code.claude.com/docs/en/llm-gateway-protocol)
  makes that list optional and Claude Code works without it. Do not add a shim
  (a small server that fakes the expected answer) for `/v1/models`.
