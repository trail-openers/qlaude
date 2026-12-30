#!/bin/sh
# #117: the self-test must not fail a WORKING server because its model thinks
# before it answers, nor warn about a variable only the launcher exports.
set -u

here=$(cd "$(dirname "$0")" && pwd)
tool=$(cd "$here/.." && pwd)/bin/qlaude

fail=0
t() { if [ "$2" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

[ -n "${QLAUDE_CI_TOKEN:-}" ] || { echo "thinking test: harness must export QLAUDE_CI_TOKEN" >&2; exit 2; }
tmp=$(mktemp -d) || { echo "thinking test: mktemp -d failed" >&2; exit 2; }
pids=''
# Invoked indirectly via trap on exit.
# shellcheck disable=SC2329
cleanup() { for _p in $pids; do kill "$_p" 2>/dev/null; done; rm -rf "$tmp"; }
trap cleanup EXIT

mkdir -p "$tmp/bin" "$tmp/home" "$tmp/conf"
printf '#!/bin/sh\necho OK\n' >"$tmp/bin/claude"
# curl shim: logs argv; FAKE_BODY answers instead of the server.
real_curl=$(command -v curl)
cat >"$tmp/bin/curl" <<EOF2
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/curl.argv"
if [ -n "\${FAKE_BODY:-}" ]; then cat >/dev/null; printf '%s200' "\$FAKE_BODY"; exit 0; fi
exec "$real_curl" "\$@"
EOF2
chmod +x "$tmp/bin/claude" "$tmp/bin/curl"
printf 'appended prompt body\n' >"$tmp/conf/SYSTEM-PROMPT.md"

stub() { # $1 = output tokens the model needs before its first text block
    rm -f "$tmp/port"
    QLAUDE_STUB_THINK_TOKENS=$1 QLAUDE_STUB_PORTFILE="$tmp/port" python3 "$here/stub_server.py" &
    pids="$pids $!"
    _i=0
    while [ "$_i" -lt 50 ] && [ ! -s "$tmp/port" ]; do _i=$((_i + 1)); sleep 0.1; done
    [ -s "$tmp/port" ] || { echo "thinking test: stub did not start" >&2; exit 2; }
    printf 'QLAUDE_ENDPOINT=http://127.0.0.1:%s\nQLAUDE_MODEL=stub-model\nQLAUDE_TOKEN=%s\n' \
        "$(cat "$tmp/port")" "$QLAUDE_CI_TOKEN" >"$tmp/conf/config.env"
    chmod 600 "$tmp/conf/config.env"
}
doc() {
    out=$(env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp/home" QLAUDE_CONFIG_DIR="$tmp/conf" \
        QLAUDE_INSTALL_DIR="$tmp/bin" QLAUDE_STUB=1 FAKE_BODY="${FAKE_BODY:-}" sh "$tool" doctor 2>&1)
    rc=$?
}
has() { printf '%s\n' "$out" | grep -qE "$1"; }

# 1. text arrives only after some thinking: the answer itself is seen.
stub 1024
doc
[ "$rc" -eq 0 ]; t "reasoning model: doctor exits 0" $?
has '^PASS 1 messages: 200 with content text'; t "reasoning model: room enough to reach the text block" $?

# 2. thinks past any budget: still a valid Messages reply, and named as such.
stub 1000000
doc
[ "$rc" -eq 0 ]; t "thinking-only reply: doctor exits 0" $?
has '^PASS 1 messages: .*thinking'; t "thinking-only reply: PASS 1 says so" $?

# 3. guard: a 200 with neither block is still a failure.
FAKE_BODY='{"type":"message","content":[],"note":"thinking"}' doc
[ "$rc" -eq 3 ]; t "200 without text or thinking block: exit 3" $?
has '^FAIL 1 messages'; t "200 without text or thinking block: FAIL 1" $?
FAKE_BODY='{"error":{"type":"thinking","message":"no"},"content":[]}' doc
[ "$rc" -eq 3 ]; t "a thinking type outside the content list does not count: exit 3" $?
FAKE_BODY='{"content": [
  {"type": "thinking", "thinking": "a } b"}
]}' doc
has '^PASS 1 messages: .*thinking'; t "  anti-vacuous: a pretty-printed thinking block does" $?

# 4. a slow model is not a dead host: long total bound, short connect bound.
QLAUDE_STUB_DELAY=16
export QLAUDE_STUB_DELAY
stub 0
unset QLAUDE_STUB_DELAY
doc
has '^PASS 1 messages'; t "a reply after 16 s still passes" $?
grep -qE -- '-m 120( |$)' "$tmp/curl.argv"; t "step 1 curl: 120 s for the reply" $?
grep -qE -- '--connect-timeout 10( |$)' "$tmp/curl.argv"; t "step 1 curl: 10 s to connect" $?

# 5. clean environment: nothing informational to report.
stub 0
doc
has '^PASS 4 info'; t "clean environment: PASS 4 info" $?
if has 'classifier'; then st=1; else st=0; fi
t "clean environment: no classifier warning" $st

exit "$fail"
