#!/bin/sh
# Offline regression for endpoint changes during setup. The fake curl records
# stdin configuration (including auth headers) but never makes a network request.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
tool="$root/bin/qlaude"

fail=0
t() { if [ "$3" -eq 0 ]; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

tmp=$(mktemp -d) || { echo "endpoint-token: mktemp failed" >&2; exit 2; }
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/conf" "$tmp/linux" "$tmp/mac" "$tmp/curl"

old_token='qlaude-ci-dummy-token-8f31'
new_token='qlaude-ci-dummy-token-replacement'
base='http://127.0.0.1:1'
new='http://127.0.0.1:2'
cf="$tmp/conf/config.env"
sec_file="$tmp/keychain"
sec_calls="$tmp/security.calls"
printf 'appended prompt body\n' >"$tmp/conf/SYSTEM-PROMPT.md"

cat >"$tmp/bin/claude" <<'SHIM'
#!/bin/sh
case "$*" in
    --version) echo fake-claude 0.0.0 ;;
    *) echo OK ;;
esac
SHIM
cat >"$tmp/curl/curl" <<'SHIM'
#!/bin/sh
{
    printf 'ARGV'
    printf ' %s' "$@"
    printf '\n'
    cat
    printf '\nEND\n'
} >>"$CURL_LOG"
printf '%s' '{"data":[{"id":"stub-model","max_model_len":131072}],"content":[{"type":"text","text":"OK"}]}200'
SHIM
real_uname=$(command -v uname)
printf '#!/bin/sh\ncase "$*" in "") echo Linux;; *) exec %s "$@";; esac\n' \
    "$real_uname" >"$tmp/linux/uname"
printf '#!/bin/sh\ncase "$*" in "") echo Darwin;; *) exec %s "$@";; esac\n' \
    "$real_uname" >"$tmp/mac/uname"
cat >"$tmp/mac/security" <<'SHIM'
#!/bin/sh
printf '%s\n' "$*" >>"$SEC_CALLS"
case $1 in
    find-generic-password)
        [ -f "$SEC_STDIN" ] || exit 44
        head -1 "$SEC_STDIN"
        exit 0
        ;;
    delete-generic-password)
        [ "${SEC_DELETE_FAIL:-}" = 1 ] || rm -f "$SEC_STDIN"
        exit 0
        ;;
    add-generic-password) cat >"$SEC_STDIN"; exit 0 ;;
esac
exit 0
SHIM
chmod +x "$tmp/bin/claude" "$tmp/curl/curl" "$tmp/linux/uname" \
    "$tmp/mac/uname" "$tmp/mac/security"

seed() {
    _seed_ep=$1
    _seed_tok=$2
    {
        printf 'QLAUDE_ENDPOINT=%s\n' "$_seed_ep"
        printf 'QLAUDE_MODEL=stub-model\nQLAUDE_AUTH=bearer\n'
        printf 'QLAUDE_CONTEXT_TOKENS=8192\nQLAUDE_EFFORT=low\n'
        printf 'QLAUDE_CLAUDE_BIN=%s\n' "$tmp/bin/claude"
        [ -z "$_seed_tok" ] || printf 'QLAUDE_TOKEN=%s\n' "$_seed_tok"
    } >"$cf"
    chmod 600 "$cf"
    cp "$cf" "$tmp/before"
}

setup_path="$tmp/linux"
setup_env_endpoint=''
setup_env_token=''
run_setup() {
    _log=$1
    shift
    env -i PATH="$setup_path:$tmp/bin:$tmp/curl:/usr/bin:/bin" HOME="$tmp" \
        QLAUDE_CONFIG_DIR="$tmp/conf" QLAUDE_INSTALL_DIR="$tmp/bin" \
        QLAUDE_STUB=1 CURL_LOG="$_log" SEC_CALLS="$sec_calls" SEC_STDIN="$sec_file" \
        SEC_DELETE_FAIL="${SEC_DELETE_FAIL:-}" \
        QLAUDE_ENDPOINT="${setup_env_endpoint:-}" QLAUDE_TOKEN="${setup_env_token:-}" \
        sh "$tool" setup "$@" --model stub-model --context 8192 --effort low \
        --claude-bin "$tmp/bin/claude"
}

# A changed endpoint must not probe with the saved file token, regardless of
# whether the endpoint came from a flag, -y, or the environment.
for mode in flags yes env; do
    seed "$base" "$old_token"
    setup_path="$tmp/linux"
    setup_env_endpoint=''
    setup_env_token=''
    : >"$tmp/curl.log"
    case $mode in
        flags) run_setup "$tmp/curl.log" --endpoint "$new" </dev/null >"$tmp/out" 2>&1 ;;
        yes) run_setup "$tmp/curl.log" -y --endpoint "$new" </dev/null >"$tmp/out" 2>&1 ;;
        env) setup_env_endpoint=$new; run_setup "$tmp/curl.log" </dev/null >"$tmp/out" 2>&1 ;;
    esac
    rc=$?
    if [ "$rc" -ne 0 ] && [ ! -s "$tmp/curl.log" ] && cmp -s "$cf" "$tmp/before" \
        && grep -q -- '--token-stdin' "$tmp/out" && grep -q 'QLAUDE_TOKEN' "$tmp/out"; then
        st=0
    else
        st=1
    fi
    t "changed endpoint ($mode) fails before probe and preserves config" 0 $st
    if grep -qF "$old_token" "$tmp/out"; then st=1; else st=0; fi
    t "changed endpoint ($mode) never prints the old token" 0 $st
done
setup_env_endpoint=''

# Explicit replacements remain valid on a changed endpoint.
for mode in env stdin; do
    seed "$base" "$old_token"
    setup_path="$tmp/linux"
    setup_env_endpoint=''
    setup_env_token=''
    : >"$tmp/curl.log"
    case $mode in
        env)
            setup_env_token=$new_token
            run_setup "$tmp/curl.log" -y --endpoint "$new" </dev/null >"$tmp/out" 2>&1
            ;;
        stdin)
            printf '%s\n' "$new_token" | run_setup "$tmp/curl.log" -y --endpoint "$new" \
                --token-stdin >"$tmp/out" 2>&1
            ;;
    esac
    rc=$?
    if [ "$rc" -eq 0 ] && grep -qF "url = \"$new/v1/models\"" "$tmp/curl.log" \
        && grep -qF "$new_token" "$tmp/curl.log" && ! grep -qF "$old_token" "$tmp/curl.log" \
        && grep -qxF "QLAUDE_TOKEN=$new_token" "$cf"; then
        st=0
    else
        st=1
    fi
    t "changed endpoint ($mode replacement) uses only the replacement" 0 $st
    if grep -qF "$old_token" "$tmp/out" || grep -qF "$new_token" "$tmp/out"; then
        st=1
    else
        st=0
    fi
    t "changed endpoint ($mode replacement) never prints tokens" 0 $st
done
setup_env_token=''

# Normalization is part of endpoint identity: these are not endpoint changes.
for suffix in '' '/' '//' '/v1' '/v1/' '/v1//'; do
    seed "$base" "$old_token"
    setup_path="$tmp/linux"
    setup_env_endpoint=''
    setup_env_token=''
    : >"$tmp/curl.log"
    run_setup "$tmp/curl.log" -y --endpoint "$base$suffix" </dev/null >"$tmp/out" 2>&1
    rc=$?
    if [ "$rc" -eq 0 ] && grep -qF "$old_token" "$tmp/curl.log" \
        && grep -qxF "QLAUDE_ENDPOINT=$base" "$cf" && cmp -s "$cf" "$tmp/before"; then
        st=0
    else
        st=1
    fi
    t "unchanged endpoint '$suffix' reuses the stored token" 0 $st
done

# Keychain-only state follows the same rules, with no real security(1) calls.
setup_path="$tmp/mac"
setup_env_endpoint=''
setup_env_token=''
seed "$base" ''
printf '%s\n' "$old_token" >"$sec_file"
: >"$sec_calls"
: >"$tmp/curl.log"
run_setup "$tmp/curl.log" -y --endpoint "$new" </dev/null >"$tmp/out" 2>&1
rc=$?
if [ "$rc" -ne 0 ] && [ ! -s "$tmp/curl.log" ] && cmp -s "$cf" "$tmp/before" \
    && grep -qF "$old_token" "$sec_file" && grep -q -- '--token-stdin' "$tmp/out"; then
    st=0
else
    st=1
fi
t "changed Keychain endpoint without replacement fails before probe" 0 $st

seed "$base" ''
printf '%s\n' "$old_token" >"$sec_file"
: >"$sec_calls"
: >"$tmp/curl.log"
run_setup "$tmp/curl.log" --endpoint "$base/v1/" </dev/null >"$tmp/out" 2>&1
rc=$?
if [ "$rc" -eq 0 ] && grep -qF "$old_token" "$tmp/curl.log" \
    && cmp -s "$cf" "$tmp/before" && grep -qF "$old_token" "$sec_file"; then
    st=0
else
    st=1
fi
t "unchanged Keychain endpoint reuses the stored token" 0 $st

# A replacement is allowed, but an old Keychain item that cannot be removed
# must abort before saving; the probe must use the replacement, never the old item.
seed "$base" ''
printf '%s\n' "$old_token" >"$sec_file"
: >"$sec_calls"
: >"$tmp/curl.log"
setup_env_token=$new_token
SEC_DELETE_FAIL=1
run_setup "$tmp/curl.log" -y --endpoint "$new" </dev/null >"$tmp/out" 2>&1
rc=$?
SEC_DELETE_FAIL=''
setup_env_token=''
if [ "$rc" -ne 0 ] && cmp -s "$cf" "$tmp/before" && grep -qF "$old_token" "$sec_file" \
    && ! grep -qF "$old_token" "$tmp/curl.log" && grep -q 'could not remove' "$tmp/out"; then
    st=0
else
    st=1
fi
t "changed Keychain endpoint aborts when old item cannot be removed" 0 $st

exit "$fail"
