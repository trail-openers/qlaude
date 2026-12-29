#!/bin/sh
# Re-running a bare `qlaude setup` must EDIT the saved config (spec §5.4
# "edits in place"): it used to keep every value and ask nothing, so the model
# could not be changed from the wizard. Enter keeps the current value; a
# changed endpoint must never receive the old server's token. Offline stubs.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
tool="$root/bin/qlaude"

fail=0
t() { if [ "$2" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

[ -n "${QLAUDE_STUB_PORT:-}" ] || { echo "setup-edit: harness must export QLAUDE_STUB_PORT" >&2; exit 2; }
[ -n "${QLAUDE_CI_TOKEN:-}" ] || { echo "setup-edit: harness must export QLAUDE_CI_TOKEN" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "SKIP setup-edit pty tests (python3 missing)"; exit 0; }

tmp=$(mktemp -d) || { echo "setup-edit: mktemp -d failed" >&2; exit 2; }
mpid=''
# Invoked indirectly via the EXIT trap.
# shellcheck disable=SC2329
cleanup() { [ -n "$mpid" ] && kill "$mpid" 2>/dev/null; rm -rf "$tmp"; return 0; }
trap cleanup EXIT

other="http://127.0.0.1:$QLAUDE_STUB_PORT" # shared stub: lists stub-model only
export QLAUDE_STUB_MODELS='alpha-one, beta-two'
export QLAUDE_STUB_PORTFILE="$tmp/multi.port"
python3 "$here/stub_server.py" &
mpid=$!
i=0
while [ "$i" -lt 50 ] && [ ! -s "$tmp/multi.port" ]; do i=$((i + 1)); sleep 0.1; done
[ -s "$tmp/multi.port" ] || { echo "FAIL setup-edit: multi-model stub did not start"; exit 1; }
base="http://127.0.0.1:$(cat "$tmp/multi.port")"

mkdir -p "$tmp/bin" "$tmp/conf"
printf '#!/bin/sh\ncase "$*" in --version) echo fake-claude 0.0.0;; *) echo OK; esac\n' >"$tmp/bin/claude"
chmod +x "$tmp/bin/claude"
# never the real macOS Keychain: these cases would delete a developer's own item
printf '#!/bin/sh\necho Linux\n' >"$tmp/bin/uname"
chmod +x "$tmp/bin/uname"
printf 'appended prompt body\n' >"$tmp/conf/SYSTEM-PROMPT.md"
cf="$tmp/conf/config.env"
_envep=QLAUDE_STUB=1 # extra child env, overridden by one case below

seed() { # model [token]
    printf 'QLAUDE_ENDPOINT=%s\nQLAUDE_MODEL=%s\nQLAUDE_AUTH=bearer\nQLAUDE_CONTEXT_TOKENS=1000\nQLAUDE_EFFORT=low\nQLAUDE_CLAUDE_BIN=claude\nQLAUDE_TOKEN=%s\n' \
        "$base" "$1" "${2:-$QLAUDE_CI_TOKEN}" >"$cf"
    chmod 600 "$cf"
    cp "$cf" "$tmp/before"
}
edit() { # feed (printf format) [setup args...] — runs setup on a pty
    _feed=$1; shift
    # shellcheck disable=SC2059  # the feed IS the format (\n escapes)
    printf "$_feed" | python3 -c '
import os, pty, select, sys, time
inp = os.read(0, 65536)
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
time.sleep(0.4)
try:
    os.write(fd, inp)
except OSError:
    pass
out = b""
t0 = time.time()
while time.time() - t0 < 20:
    if not select.select([fd], [], [], 0.5)[0]:
        continue
    try:
        b = os.read(fd, 4096)
    except OSError:
        break
    if not b:
        break
    out += b
try:
    os.kill(pid, 9)
except OSError:
    pass
sys.stdout.buffer.write(out); sys.stdout.buffer.flush()
' env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" QLAUDE_STUB=1 "$_envep" \
        QLAUDE_CONFIG_DIR="$tmp/conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        sh "$tool" setup "$@" >"$tmp/raw" 2>&1 || true
    tr -d '\r' <"$tmp/raw" | LC_ALL=C sed "s/$(printf '\033')\[[0-9;]*m//g" >"$tmp/out"
}
has() { grep -qxF "$1" "$cf"; }

# --- the reported bug: change only the model
seed alpha-one
edit '\n2\n\n\n'
has QLAUDE_MODEL=beta-two; t "edit: picking 2 changes the model" $?
has "QLAUDE_TOKEN=$QLAUDE_CI_TOKEN" && has QLAUDE_CONTEXT_TOKENS=1000 && has QLAUDE_EFFORT=low
t "edit: token, context and effort kept on Enter" $?
grep -qF '1) alpha-one (current)' "$tmp/out"; t "edit: saved model marked (current)" $?
! grep -qF "$QLAUDE_CI_TOKEN" "$tmp/out"; t "edit: token never printed" $?

# --- Enter everywhere is a no-op
seed beta-two
edit '\n\n\n\n'
cmp -s "$cf" "$tmp/before"; t "edit: Enter everywhere leaves the config identical" $?
grep -qF 'saved ' "$tmp/out"; t "  anti-vacuous: that run really reached the save" $?

# --- a mistyped number must not switch models
seed beta-two
edit '\n9\n\n\n'
has QLAUDE_MODEL=beta-two; t "edit: number not on the list keeps the current model" $?
grep -qF 'not one of the listed numbers' "$tmp/out"; t "edit: and says so" $?

seed beta-two
edit '\n 1 \n\n\n'
has QLAUDE_MODEL=alpha-one; t "edit: spaces around the number are ignored" $?
for _bad in '-1' '\033[A'; do
    seed beta-two
    edit "\n$_bad\n\n\n"
    has QLAUDE_MODEL=beta-two; t "edit: stray input '$_bad' keeps the current model" $?
done

# --- unlisted ids
seed hidden-route
edit '\n\n\n\n'
has QLAUDE_MODEL=hidden-route; t "edit: Enter keeps a current model the server does not list" $?
seed alpha-one
edit '\ntyped-id\n\n\n'
has QLAUDE_MODEL=typed-id; t "edit: typed text is saved as the model id" $?

# --- context and effort are editable
seed alpha-one
edit '\n2\n5000\nxhigh\n'
has QLAUDE_CONTEXT_TOKENS=5000 && has QLAUDE_EFFORT=xhigh; t "edit: context and effort changed" $?

# --- same endpoint retyped with /v1 is not a change
seed alpha-one
edit "$base/v1/\n\n\n\n"
cmp -s "$cf" "$tmp/before"; t "edit: same endpoint retyped with /v1/ keeps the token" $?

# --- endpoint change: old token dropped, new one asked, old model not kept
seed alpha-one old-server-token
edit "$other\n$QLAUDE_CI_TOKEN\n\n\n\n"
has "QLAUDE_ENDPOINT=$other" && has "QLAUDE_TOKEN=$QLAUDE_CI_TOKEN"
t "edit: endpoint change asks for and saves a new token" $?
! grep -qF old-server-token "$cf"; t "edit: old server's token is gone" $?
has QLAUDE_MODEL=stub-model; t "edit: model the new server lacks is not kept on Enter" $?
# ...also when the saved endpoint is unreadable, so there is nothing to compare
seed alpha-one old-server-token
sed 's/^QLAUDE_ENDPOINT=.*/QLAUDE_ENDPOINT="broken/' "$tmp/before" >"$cf"
edit "$other\n$QLAUDE_CI_TOKEN\n\n\n\n"
has "QLAUDE_TOKEN=$QLAUDE_CI_TOKEN"; t "edit: corrupt saved endpoint also drops the stored token" $?
# ...and when the new endpoint comes from the environment
seed alpha-one old-server-token
_envep="QLAUDE_ENDPOINT=$other"
edit "$QLAUDE_CI_TOKEN\n\n\n\n"
_envep=QLAUDE_STUB=1
has "QLAUDE_TOKEN=$QLAUDE_CI_TOKEN"; t "edit: endpoint changed via env also drops the stored token" $?
seed alpha-one old-server-token
edit "$other\n\n"
cmp -s "$cf" "$tmp/before" && grep -qF 'no token' "$tmp/out"
t "edit: endpoint change without a new token saves nothing" $?

# --- flags and -y keep the old no-questions behaviour
seed alpha-one
edit '' --model beta-two
has QLAUDE_MODEL=beta-two && ! grep -qF 'endpoint URL' "$tmp/out"; t "flags: --model asks nothing" $?
seed alpha-one
edit '' -y
cmp -s "$cf" "$tmp/before" && grep -qF 'saved ' "$tmp/out" && ! grep -qF 'endpoint URL' "$tmp/out"; t "-y: asks nothing, config identical" $?

exit "$fail"
