#!/bin/sh
# #118: the context window and the effort belong to the MODEL. Setup learns the
# window from the server (model list, else the error to one oversized request),
# asks when the server says nothing, and never carries the old model's values
# over. Offline stubs only.
set -u

here=$(cd "$(dirname "$0")" && pwd)
tool=$(cd "$here/.." && pwd)/bin/qlaude

fail=0
t() { if [ "$2" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

[ -n "${QLAUDE_CI_TOKEN:-}" ] || { echo "setup-limits: harness must export QLAUDE_CI_TOKEN" >&2; exit 2; }
tmp=$(mktemp -d) || { echo "setup-limits: mktemp -d failed" >&2; exit 2; }
pids=''
# Invoked indirectly via the EXIT trap.
# shellcheck disable=SC2329
cleanup() { for _p in $pids; do kill "$_p" 2>/dev/null; done; rm -rf "$tmp"; }
trap cleanup EXIT

stub() { # name models list-length error-length — sets _url
    QLAUDE_STUB_MODELS=$2 QLAUDE_STUB_MAX_LEN=$3 QLAUDE_STUB_ERR_LEN=$4 \
        QLAUDE_STUB_PORTFILE="$tmp/$1.port" python3 "$here/stub_server.py" &
    pids="$pids $!"
    _i=0
    while [ "$_i" -lt 50 ] && [ ! -s "$tmp/$1.port" ]; do _i=$((_i + 1)); sleep 0.1; done
    [ -s "$tmp/$1.port" ] || { echo "FAIL setup-limits: stub $1 did not start"; exit 1; }
    _url="http://127.0.0.1:$(cat "$tmp/$1.port")"
}
stub listed 'big-mini:8192, big:524288, zero:0, huge:99999999999999999999' '' 0; listed=$_url
stub error 'one, two' '' 65536; error=$_url
stub silent 'one, two' '' 0; silent=$_url

mkdir -p "$tmp/bin" "$tmp/conf"
printf '#!/bin/sh\necho OK\n' >"$tmp/bin/claude"
printf '#!/bin/sh\necho Linux\n' >"$tmp/bin/uname" # never a developer's real Keychain
real_curl=$(command -v curl)
cat >"$tmp/bin/curl" <<EOF2
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/curl.argv"
_in=\$(cat); printf '%s\n' "\$_in" >>"$tmp/curl.stdin"
printf '%s' "\$_in" | exec "$real_curl" "\$@"
EOF2
chmod +x "$tmp/bin/claude" "$tmp/bin/uname" "$tmp/bin/curl"
printf 'appended prompt body\n' >"$tmp/conf/SYSTEM-PROMPT.md"
cf="$tmp/conf/config.env"

seed() { # endpoint model context effort
    printf 'QLAUDE_ENDPOINT=%s\nQLAUDE_MODEL=%s\nQLAUDE_AUTH=bearer\nQLAUDE_CONTEXT_TOKENS=%s\nQLAUDE_EFFORT=%s\nQLAUDE_CLAUDE_BIN=claude\nQLAUDE_TOKEN=%s\n' \
        "$1" "$2" "$3" "$4" "$QLAUDE_CI_TOKEN" >"$cf"
    chmod 600 "$cf"; cp "$cf" "$tmp/before"; : >"$tmp/curl.stdin"; : >"$tmp/curl.argv"
}
fresh() { rm -f "$cf"; : >"$tmp/curl.stdin"; : >"$tmp/curl.argv"; }
child() { env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp" QLAUDE_STUB=1 \
    QLAUDE_CONFIG_DIR="$tmp/conf" QLAUDE_INSTALL_DIR="$tmp/bin" "$@"; }
unattended() { # setup args — no terminal, token on stdin
    printf '%s\n' "$QLAUDE_CI_TOKEN" | child sh "$tool" setup -y --token-stdin "$@" >"$tmp/out" 2>&1; rc=$?
}
tty_setup() { # feed (printf format) [setup args...]
    _feed=$1; shift
    # shellcheck disable=SC2059  # the feed IS the format (\n escapes)
    printf "$_feed" | child python3 -c '
import os, pty, select, sys, time
inp = os.read(0, 65536)
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
time.sleep(0.4)
os.write(fd, inp)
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
sys.stdout.buffer.write(out)
' sh "$tool" setup "$@" 2>&1 | tr -d '\r' >"$tmp/out"
}
has() { grep -qxF "$1" "$cf" 2>/dev/null; }
said() { grep -qE "$1" "$tmp/out"; }
oversized() { [ "$(grep -c 'max_tokens.*: 10000000,' "$tmp/curl.stdin")" -eq "$1" ]; }

# --- the reported case: new model, Enter must not mean the old model's window
seed "$listed" big-mini 8192 xhigh
tty_setup '\n2\n\n\n'
has QLAUDE_MODEL=big && has QLAUDE_CONTEXT_TOKENS=524288; t "switch: Enter takes the new model's window, not that of a longer id listed first" $?
said 'server reports 524288'; t "switch: the source of the number is named" $?
has QLAUDE_EFFORT=medium; t "switch: effort falls back to medium, not the old model's" $?
oversized 0; t "switch: no oversized request when the list has the limit" $?
seed "$listed" big 524288 low
tty_setup '\n1\n\n\n'
has QLAUDE_CONTEXT_TOKENS=8192; t "switch back: the other model's window" $?
! said 'modelperm'; t "picker: vLLM permission ids are not offered as models" $?
! said '^big-mini$'; t "picker: the model list is printed once" $?

# --- same name, wrong saved value: the server's number is offered
seed "$listed" big 262144 max
tty_setup '\n\n\n\n'
has QLAUDE_CONTEXT_TOKENS=524288; t "same model: Enter corrects a stale window" $?
said 'saved: 262144'; t "same model: the saved value is shown next to it" $?
has QLAUDE_EFFORT=max; t "same model: saved effort kept" $?

# --- limit only in the error text
seed "$error" one 1000 low
tty_setup '\n2\n\n\n'
has QLAUDE_CONTEXT_TOKENS=65536; t "error text: limit read from one oversized request" $?
oversized 1; t "error text: exactly one oversized request" $?
! grep -qF "$QLAUDE_CI_TOKEN" "$tmp/curl.argv"; t "error text: token never in curl argv" $?
grep -qF "$QLAUDE_CI_TOKEN" "$tmp/curl.stdin"; t "  anti-vacuous: token went through stdin" $?

# --- nothing reported: ask, no default
seed "$silent" one 1000 low
tty_setup '\n2\n\nabc\n77000\n\n'
has QLAUDE_MODEL=two && has QLAUDE_CONTEXT_TOKENS=77000; t "silent server: Enter and text are refused, digits taken" $?
! said 'Enter = (1000|262144)'; t "silent server: no invented default is offered" $?
seed "$silent" one 1000 low
tty_setup '\n\n\n\n'
has QLAUDE_CONTEXT_TOKENS=1000; t "silent server, same model: Enter keeps the saved window" $?
seed "$listed" zero 1000 low
tty_setup '\n\n\n\n'
has QLAUDE_CONTEXT_TOKENS=1000; t "a reported limit of 0 is not a limit" $?
seed "$listed" huge 1000 low
tty_setup '\n\n\n\n'
has QLAUDE_CONTEXT_TOKENS=1000; t "an absurdly large reported limit is not a limit" $?
seed "$silent" one 1000 low
tty_setup '\n2\n\n\n\n'
cmp -s "$cf" "$tmp/before" && said 'nothing saved'; t "silent server: no answer in three tries saves nothing and says so" $?

seed "$listed" big 524288 low
tty_setup '\nbig\nx\ny\nz\n'
cmp -s "$cf" "$tmp/before" && said 'nothing saved' && ! said 'does not report'; t "three non-numbers: stops without blaming the server" $?

# --- flags on a terminal: --model alone still asks nothing
seed "$listed" big 524288 xhigh
tty_setup '' --model big-mini
has QLAUDE_CONTEXT_TOKENS=8192 && has QLAUDE_EFFORT=medium; t "--model: window and effort follow the model" $?
! said 'Enter ='; t "--model: asks nothing" $?
seed "$listed" big 524288 low
tty_setup '' --model big-mini --context 4000 --effort max
has QLAUDE_CONTEXT_TOKENS=4000 && has QLAUDE_EFFORT=max; t "--context and --effort win over the server" $?

# --- unattended
seed "$listed" big 1000 max
unattended
cmp -s "$cf" "$tmp/before"; t "-y, same model: config identical" $?
[ "$rc" -eq 0 ] && oversized 0; t "-y, same model: no oversized request" $?
seed "$silent" one 1000 low
grep -v CONTEXT "$tmp/before" >"$cf" # hand-written config, installer update
unattended
[ "$rc" -eq 0 ] && has QLAUDE_CONTEXT_TOKENS=262144 && said 'warning: .*--context'; t "-y, same model, none saved or reported: writes down the launcher's default, warns" $?
seed "$silent" one 1000 low
unattended --model two
[ "$rc" -ne 0 ] && cmp -s "$cf" "$tmp/before" && said '\-\-context'; t "-y, new model, nothing reported: stops, names --context, saves nothing" $?
seed "$listed" big 1000 max
unattended --endpoint "$error"
has "QLAUDE_ENDPOINT=$error" && has QLAUDE_CONTEXT_TOKENS=65536 && has QLAUDE_EFFORT=medium
t "-y, new endpoint: window and effort are not carried over" $?
fresh
unattended --endpoint "$silent" --model one
[ "$rc" -ne 0 ] && [ ! -f "$cf" ] && said '\-\-context'; t "-y, first setup, nothing reported: stops instead of guessing" $?
unattended --endpoint "$silent" --model one --context 32768
[ "$rc" -eq 0 ] && has QLAUDE_CONTEXT_TOKENS=32768; t "  and --context completes it" $?
fresh
unattended --endpoint "$listed" --model big --context 600000
has QLAUDE_CONTEXT_TOKENS=600000 && said 'warning: .*524288'; t "a window above the reported limit is saved with a warning" $?

exit "$fail"
