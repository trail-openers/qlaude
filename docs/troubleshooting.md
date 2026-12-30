# If something fails

[← Back to the README](../README.md)

Run `qlaude doctor` first — it repeats the five checks and names the failing
one. Then match the symptom. For a from-scratch check, go through
[Verify, in this order](verify.md).

| Symptom | Real cause | Fix |
|---|---|---|
| "issue with the selected model … may not exist" | almost always a 404: wrong path (`/v1` suffix), wrong served name, or auth | check base URL against the Setup block in [Environment variables](environment.md), then curl `/v1/messages` |
| `Invalid Authorization header value` | corrupted token or quotes introduced by copy-pasting between chat and shell | re-export with plain straight quotes (ASCII); verify with `cat -A` |
| Long sessions die with "context length exceeded" | the configured window is larger than the server's, or unset (Claude Code then assumes 1M) | run `qlaude setup` again and press Enter at the context question: it offers the limit the server reports. Under the bypass: `CLAUDE_CODE_MAX_CONTEXT_TOKENS` (≤ `--max-model-len`) |
| Claude Code compacts the conversation far too early | the configured window is smaller than the server's, often left over from another model | the same: `qlaude setup`, Enter at the context question |
| `Unexpected reasoning effort ... Supported types are ...` | the model's chat template does not know the effort level you chose; the list comes from the model, not from vLLM or qlaude | `qlaude setup --effort <level>` with one the error lists (under the plain-`claude` bypass: `CLAUDE_CODE_EFFORT_LEVEL`). To accept every level, map them on the server: `--reasoning-effort-map` in the [checklist](server-checklist.md) |
| Model "writes" files but nothing changes | server has no tool-call parser, so tool calls arrived as text | `--tool-call-parser` at vLLM start |
| "this session isn't eligible … not compatible with this update" | Auto mode is Claude Code screening every action with a safety classifier before it runs. Claude Code asked for Anthropic's server-side version of that check and the endpoint cannot answer it. The message is a billing notice, not a failure. Current launcher versions prevent it through 2027-02-15 (see [Auto mode](auto-mode.md)). | Launch through `qlaude`; it exports `CLAUDE_CODE_AUTO_MODE_SERVER=0`. If you had set `QLAUDE_AUTO_MODE_SERVER=on` in your config and your gateway (a proxy in front of your server — see [Gateways](gateways.md)) cannot forward those checks, remove that setting (see [Auto mode](auto-mode.md)). |
| Resume stops at "This session belongs to another account" | Claude Code 2.1.339+ prompts when the transcript was last stamped by a claude.ai account but the resume runs under your API token; a launcher binary older than the fix exports no off-switch | Re-run the installer — current `qlaude` disables that prompt by default (see `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG` in [Environment variables](environment.md)). On an old binary: `CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1 qlaude --resume` |
| ECONNREFUSED through a corporate or container proxy | Claude Code is a Node.js app: it ignores `*_proxy` variables unless `NODE_USE_ENV_PROXY=1`, and proxies can break its streaming responses | If the server is directly reachable: run `claude` with the proxy variables unset. If you must traverse a proxy: set `NODE_USE_ENV_PROXY=1` plus `HTTPS_PROXY`, then test streaming with `claude -p` before trusting it. |
| `Auto mode can't check actions in this session, so this one needs your approval` (quoted from the Claude Code terminal notice) | Post-2027-02-15 auto mode cannot verify the action: the server-side check is unavailable and the built-in fallback is not offered (per the Claude Code terminal notice, unverified upstream) | `qlaude --permission-mode acceptEdits` (or `qlaude --permission-mode default` for Manual); optionally `QLAUDE_AUTO_MODE_SERVER=on` behind a live gateway implementing the [pass-through contract](auto-mode.md) — see [Auto mode](auto-mode.md) |
