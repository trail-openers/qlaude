# Setup edits in place — short design (small change)

**Status:** owner-approved 2026-12-29 (approach A, including merge once gates,
review and CI pass).

## Intent and why

The owner needs to change the model qlaude uses, and `qlaude setup` gives no
way to do it: a re-run keeps every saved value and asks nothing, so the model
picker never appears. The REV-2 spec (§5.4) already says a re-run "previews
current values, edits in place"; only the preview half was built.

## Goals

- A bare `qlaude setup` in a terminal, with a saved config, asks endpoint,
  model, context window and effort again. Enter keeps the current value.
- Changing the endpoint also works in the same run (owner follow-up question).

## Non-goals

- A `qlaude model` command; multi-endpoint profiles (AGENTS.md §5).
- Asking for the Claude binary, or changing the first-run interview.

## Anti-goals

- Sending a stored token to a server it was not entered for.
- Turning an installer update into an interview.

## Approaches considered

1. **`qlaude setup` becomes editable** (chosen): fixes the command people
   already reach for and covers every setting.
2. **A `qlaude model` command**: quicker for frequent switching, but one more
   command to learn while `setup` stays confusing.

## Behaviour (decided)

- **When:** stdin is a terminal, no flags were passed, and `config.env`
  exists. `-y`, any flag, or no terminal behaves as before. A `QLAUDE_*`
  value from the environment still wins and is not asked.
- **Model:** the discovered ids are numbered and the saved one is marked
  `(current)`. Enter keeps the current id even when it is not listed or the
  probe failed. A number picks from the list; a number not on the list keeps
  the current id and says so; any other text is taken as an id.
- **Endpoint changed:** the stored token is dropped and asked for again. The
  old model stays the default only if the new server lists it; otherwise the
  first-run picker is used.
- **Token, endpoint unchanged:** kept without asking. A token that lives in
  the macOS Keychain stays there and is not copied into the file.
- **macOS Keychain, endpoint changed:** the launcher reads the Keychain before
  the file, so an old item would be sent to the new server. Setup removes it
  before saving, and saves nothing if it cannot be removed.
- **Context window:** asked with the current value as default, naming the
  model, because a smaller window than configured makes compaction fire late.
- **Installer:** passes `-y` when `config.env` exists, so updates ask nothing.

## Constraints

POSIX sh; `shellcheck -s sh --severity=style` and `dash -n` clean; offline
tests only; `bin/qlaude` within its line budget; `install.sha256` regenerated.
