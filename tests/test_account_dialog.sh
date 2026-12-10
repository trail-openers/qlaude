#!/bin/sh
# account-dialog-off (host-side TODO #92): Claude Code >= 2.1.339 gates resume behind a
# "This session belongs to another account" consent prompt that blocks
# `qlaude --resume` for any session ever stamped claude.ai-owned; the qlaude
# launcher therefore defaults CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG to 1, and a
# value the user exports (including 0) must win for that launch — it is never
# overwritten. Empty export equals unset (owner ruling 2026-11-18, same
# reading as NO_COLOR).
# Stand-in claude bin only — offline, never a live endpoint.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
tool="$root/bin/qlaude"

fail=0
t() {
    if [ "$3" -eq 0 ]; then
        echo "PASS $1"
    else
        echo "FAIL $1"
        fail=1
    fi
}

tmp=$(mktemp -d) || { echo "account-dialog: mktemp -d failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT

# --- stand-in claude: records its own environment (test_effort_env.sh pattern)
mkdir -p "$tmp/bin"
cat >"$tmp/bin/claude" <<'SHIM'
#!/bin/sh
env >"$SHIM_ENV"
SHIM
chmod +x "$tmp/bin/claude"

# --- config fixture (mode 0600 under QLAUDE_CONFIG_DIR, per spec §5.2)
conf="$tmp/conf"
mkdir -p "$conf"
cat >"$conf/config.env" <<'CFG'
QLAUDE_ENDPOINT=https://models.example.com
QLAUDE_MODEL=my-model
QLAUDE_TOKEN=dialog-token-7c1a
CFG
chmod 600 "$conf/config.env"
printf 'prompt body\n' >"$conf/SYSTEM-PROMPT.md"

run_export() { # run_export <value> — launch with the var exported
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ENV="$tmp/env" \
        CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG="$1" \
        sh "$tool" launch
}
run_plain() { # launch with no CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG anywhere
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ENV="$tmp/env" \
        sh "$tool" launch
}

# 1. Baseline — no export anywhere → the launcher default 1 reaches the child.
rm -f "$tmp/env"
run_plain >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1' "$tmp/env"
t "baseline: launcher exports the disable default" 0 $?

# 2. User export 0 reaches the child verbatim (anti-squash, the #105 class).
rm -f "$tmp/env"
run_export 0 >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=0' "$tmp/env"
t "exported 0 wins (stock prompt stays recoverable)" 0 $?

# 3. User export 1 passes through.
rm -f "$tmp/env"
run_export 1 >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1' "$tmp/env"
t "exported 1 reaches the child" 0 $?

# 4. Empty export equals unset → the default 1 applies.
rm -f "$tmp/env"
run_export '' >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG=1' "$tmp/env"
t "empty export equals unset (default used)" 0 $?

# 5. Contract pin (anti-vacuous for A6): the exported name is listed in the
#    QLAUDE_EXPORTS constant.
grep -q "^QLAUDE_EXPORTS='.*CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG" "$tool"
t "QLAUDE_EXPORTS constant names the var" 0 $?

exit "$fail"
