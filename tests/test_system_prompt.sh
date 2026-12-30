#!/bin/sh
# #118: the behavior prompt is optional. QLAUDE_SYSTEM_PROMPT picks the shipped
# file (unset), none (off) or the user's own (absolute path), for launch and
# doctor alike, and setup must not lose the choice. Stand-in claude only.
set -u

here=$(cd "$(dirname "$0")" && pwd)
tool=$(cd "$here/.." && pwd)/bin/qlaude

fail=0
t() { if [ "$2" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

[ -n "${QLAUDE_STUB_PORT:-}" ] || { echo "system-prompt: harness must export QLAUDE_STUB_PORT" >&2; exit 2; }
[ -n "${QLAUDE_CI_TOKEN:-}" ] || { echo "system-prompt: harness must export QLAUDE_CI_TOKEN" >&2; exit 2; }
tmp=$(mktemp -d) || { echo "system-prompt: mktemp -d failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/conf"
cat >"$tmp/bin/claude" <<'SHIM'
#!/bin/sh
printf '%s\n' "$@" >"$SHIM_ARGV"
echo OK
SHIM
printf '#!/bin/sh\necho Linux\n' >"$tmp/bin/uname" # never a developer's real Keychain
chmod +x "$tmp/bin/claude" "$tmp/bin/uname"
printf 'shipped\n' >"$tmp/conf/SYSTEM-PROMPT.md"
printf 'mine\n' >"$tmp/my prompt.md"

conf() { # [extra line]
    printf 'QLAUDE_ENDPOINT=http://127.0.0.1:%s\nQLAUDE_MODEL=stub-model\nQLAUDE_TOKEN=%s\n' \
        "$QLAUDE_STUB_PORT" "$QLAUDE_CI_TOKEN" >"$tmp/conf/config.env"
    [ -z "${1:-}" ] || printf '%s\n' "$1" >>"$tmp/conf/config.env"
    chmod 600 "$tmp/conf/config.env"
}
q() { # [VAR=value] subcommand...
    : >"$tmp/argv"
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" QLAUDE_STUB=1 SHIM_ARGV="$tmp/argv" \
        QLAUDE_CONFIG_DIR="$tmp/conf" QLAUDE_INSTALL_DIR="$tmp/bin" "$_env" \
        sh "$tool" "$@" >"$tmp/out" 2>&1; rc=$?
}
_env=QLAUDE_STUB=1
arg() { grep -qxF -- "$1" "$tmp/argv"; }

conf; q launch hello
arg --append-system-prompt-file && arg "$tmp/conf/SYSTEM-PROMPT.md"; t "unset: shipped prompt appended" $?

conf QLAUDE_SYSTEM_PROMPT=off; q launch hello
arg hello && ! arg --append-system-prompt-file; t "off: nothing appended, arguments intact" $?
[ ! -s "$tmp/out" ] || ! grep -qi 'SYSTEM-PROMPT' "$tmp/out"; t "off: no note about a missing file" $?
mv "$tmp/conf/SYSTEM-PROMPT.md" "$tmp/sp"; q doctor
[ "$rc" -eq 0 ]; t "off: doctor does not need the file" $?
mv "$tmp/sp" "$tmp/conf/SYSTEM-PROMPT.md"

conf "QLAUDE_SYSTEM_PROMPT=$tmp/my prompt.md"; q launch hello
arg "$tmp/my prompt.md" && ! arg "$tmp/conf/SYSTEM-PROMPT.md"; t "path: own file appended instead (spaces survive)" $?
q config
grep -qxF "system_prompt=$tmp/my prompt.md" "$tmp/out"; t "path: shown by qlaude config" $?

_env=QLAUDE_SYSTEM_PROMPT=off
q launch hello
! arg --append-system-prompt-file; t "environment beats config.env" $?
_env=QLAUDE_STUB=1

conf QLAUDE_SYSTEM_PROMPT=/nonexistent/p.md; q doctor
[ "$rc" -eq 2 ] && grep -qF /nonexistent/p.md "$tmp/out" && grep -qF QLAUDE_SYSTEM_PROMPT "$tmp/out"
t "missing own file: doctor names the file and the setting" $?
q launch hello
arg hello && grep -qF /nonexistent/p.md "$tmp/out"; t "missing own file: launch continues with a note" $?

mv "$tmp/conf/SYSTEM-PROMPT.md" "$tmp/sp"; mkdir "$tmp/conf/SYSTEM-PROMPT.md"
conf; q doctor
[ "$rc" -eq 2 ]; t "a directory in place of the shipped file: doctor says so" $?
rmdir "$tmp/conf/SYSTEM-PROMPT.md"; mv "$tmp/sp" "$tmp/conf/SYSTEM-PROMPT.md"
conf "QLAUDE_SYSTEM_PROMPT=$tmp"; q launch hello
arg hello && ! arg --append-system-prompt-file; t "a directory is not a prompt file: not appended" $?
q doctor
[ "$rc" -eq 2 ]; t "  and doctor says so" $?

conf QLAUDE_SYSTEM_PROMPT=p.md; q launch hello
[ "$rc" -ne 0 ] && [ ! -s "$tmp/argv" ] && grep -qi 'absolute' "$tmp/out"; t "relative path refused (would depend on the project directory)" $?

# setup rewrites config.env: hand-set keys must survive it
conf QLAUDE_SYSTEM_PROMPT=off
printf 'QLAUDE_AUTO_MODE_SERVER=on\n' >>"$tmp/conf/config.env"
q setup -y
grep -qF 'saved ' "$tmp/out" && grep -qxF QLAUDE_SYSTEM_PROMPT=off "$tmp/conf/config.env" \
    && grep -qxF QLAUDE_AUTO_MODE_SERVER=on "$tmp/conf/config.env"
t "setup keeps QLAUDE_SYSTEM_PROMPT and QLAUDE_AUTO_MODE_SERVER" $?

exit "$fail"
