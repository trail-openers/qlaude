#!/bin/sh
# effort-env-respect (#105, plan 2026-11-23): a user-exported
# CLAUDE_CODE_EFFORT_LEVEL must beat the config effort for that launch —
# the "qlaude-always-wins" export used to squash it (Claude Code's own
# precedence puts the env var above /effort, --effort and settings).
# Invalid values warn naming the accepted set and fall back to config;
# every Claude Code level passes unchanged (#118); empty
# equals unset (owner ruling 2026-11-18, same reading as NO_COLOR).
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

tmp=$(mktemp -d) || { echo "effort-env: mktemp -d failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT

# --- stand-in claude: records argv and its own environment (test_launch.sh pattern)
mkdir -p "$tmp/bin"
cat >"$tmp/bin/claude" <<'SHIM'
#!/bin/sh
printf '%s\n' "$@" >"$SHIM_ARGV"
env >"$SHIM_ENV"
SHIM
chmod +x "$tmp/bin/claude"

# --- config fixture (mode and path per spec §5.2); effort pinned in the FILE
conf="$tmp/conf"
mkdir -p "$conf"
cat >"$conf/config.env" <<'CFG'
QLAUDE_ENDPOINT=https://models.example.com
QLAUDE_MODEL=my-model
QLAUDE_TOKEN=effort-token-7c1a
QLAUDE_EFFORT=medium
CFG
chmod 600 "$conf/config.env"
printf 'prompt body\n' >"$conf/SYSTEM-PROMPT.md"

run_export() { # run_export <effort-value> — launch with the var exported
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ARGV="$tmp/argv" SHIM_ENV="$tmp/env" \
        CLAUDE_CODE_EFFORT_LEVEL="$1" \
        sh "$tool" launch
}
run_plain() { # launch with no CLAUDE_CODE_EFFORT_LEVEL anywhere
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        SHIM_ARGV="$tmp/argv" SHIM_ENV="$tmp/env" \
        sh "$tool" launch
}

# 1. Anti-vacuous baseline: no export → config effort reaches the child.
run_plain >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "baseline: config effort exported without a user value" 0 $?

# 2. A valid export wins over the config (the xhigh grief #105 fixes).
run_export xhigh >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=xhigh' "$tmp/env"
t "exported xhigh beats QLAUDE_EFFORT=medium" 0 $?
if grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"; then st=1; else st=0; fi
t "  config value does not also appear" 0 $st

# 3. high and max reach the child as exported, without a note (#118).
for _lv in high max; do
    run_export "$_lv" >/dev/null 2>"$tmp/err"
    grep -qx "CLAUDE_CODE_EFFORT_LEVEL=$_lv" "$tmp/env"
    t "exported $_lv passes unchanged" 0 $?
    if grep -qi 'effort' "$tmp/err"; then st=1; else st=0; fi
    t "  and prints no note" 0 $st
done

# 4. Invalid value warns naming the accepted set, falls back to config
#    (a silent pass-through would surface as an untraceable server 400).
run_export bogus >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "invalid export falls back to config effort" 0 $?
grep -qiE 'not a|effort' "$tmp/err"
t "  invalid value warns on stderr" 0 $?
if grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=bogus' "$tmp/env"; then st=1; else st=0; fi
t "  invalid value never reaches the child env" 0 $st

# 5. Empty equals unset (owner ruling 2026-11-18, same as NO_COLOR).
run_export '' >/dev/null 2>"$tmp/err"
grep -qx 'CLAUDE_CODE_EFFORT_LEVEL=medium' "$tmp/env"
t "empty export equals unset (config used)" 0 $?

exit "$fail"
