# Behavior prompt (optional)

[← Back to the README](../README.md)

[`SYSTEM-PROMPT.md`](../SYSTEM-PROMPT.md) is a short set of rules that
qlaude adds to Claude Code's own system prompt. They repeat, more firmly, what
the default prompt already asks for (act instead of narrating, report outcomes
faithfully) because some models ignore it there. No rule depends on which
model you run.

## Switch it off, or use your own

Set `QLAUDE_SYSTEM_PROMPT` in `~/.config/qlaude/config.env`, or in the
environment for one launch:

| Value | Effect |
|---|---|
| unset (default) | the shipped `SYSTEM-PROMPT.md` in the config directory |
| `off` | nothing is added |
| an absolute path, such as `/home/me/my-prompt.md` | your file is added instead |

Keep your own rules in your own file: re-running the installer replaces the
shipped one. `qlaude setup` keeps this setting. A model that already behaves
well may need no extra prompt; try `QLAUDE_SYSTEM_PROMPT=off qlaude` and
compare.

Without qlaude, load a file yourself. **Append** it, never replace the system
prompt: replacing strips Claude Code's tool instructions.

```bash
claude --append-system-prompt-file SYSTEM-PROMPT.md
```

## What each rule prevents

The reports below are examples. Each was filed against one particular model;
the failures are not specific to it.

| Rule in SYSTEM-PROMPT.md | Failure it prevents | Example reports |
|---|---|---|
| Act, never announce | the model says what it will do and ends the turn without calling the tool; the loop treats it as done | [QwenLM/Qwen3.8#150](https://github.com/QwenLM/Qwen3.8/issues/150), [r/LocalLLaMA](https://www.reddit.com/r/LocalLLaMA/comments/1swdjkz/qwen_36_27b_in_claude_code_says_it_will_do) (snippet-level) |
| Tools are a channel, not text | tool-call syntax appears in the reply instead of being executed | [vllm#39056](https://github.com/vllm-project/vllm/issues/39056), [r/LocalLLM](https://www.reddit.com/r/LocalLLM/comments/1uiixjz/qwen25coder7b_emits_tool_calls_that_opencode) (snippet-level) |
| Reply in the user's language | the language drifts during a session | [qwen-code#6943](https://github.com/QwenLM/qwen-code/issues/6943), [r/LocalLLaMA](https://www.reddit.com/r/LocalLLaMA/comments/1kad08f/qwen_3_wants_to_respond_in_chinese_even_when_not) (snippet-level) |
| No preamble or apology | long explanations before each tool call | the threads above |
| Identity | the model claims to be Claude because the default prompt says so | see below |

Reddit threads are cited at search-snippet level (full threads were not
fetchable from here); GitHub issues were read in full.

## What deliberately is NOT in the file

- **Tool-call format instructions.** The server's chat template and tool-call
  parser decide the wire format, and a prompt rule can conflict with them. Fix
  the parser, not the prompt: see the [server checklist](server-checklist.md).
- **Thinking on/off, repetition loops.** Server and request settings (reasoning
  parser, sampling), not prompt rules. Follow the model's own card.
- **Permission policy.** Harness config (permission modes, allowlists), not
  model behavior.

## Identity, all the way down (optional mod)

Claude Code's default prompt tells the model it is Claude and lists Claude
model versions. The identity rule overrules that, but if you want it removed
rather than contradicted, [`ruihe774/cc-neutral-system-prompt`](https://github.com/ruihe774/cc-neutral-system-prompt)
(Unlicense, small personal project — evaluate before trusting) is a
reference implementation that strips the Anthropic-specific sections and
swaps in a provider-neutral identity line. Our single identity rule covers
the observed symptom without a harness mod.
