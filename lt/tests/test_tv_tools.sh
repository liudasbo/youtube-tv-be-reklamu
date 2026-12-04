#!/usr/bin/env bash
# Tests for lt/tv.sh and lt/devmode-renew.sh that need neither a TV nor LG's
# server: stand-ins for the webOS CLI, for `nc`, for `osascript` and for the
# server live in a temporary folder.
#
#   bash lt/tests/test_tv_tools.sh
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ytlt-test.XXXXXX")"
server_pid=""
cleanup() {
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

failures=0
pass() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n' "$1"
  shift
  printf '     %s\n' "$@"
  failures=$((failures + 1))
}
expect_eq() { # NAME EXPECTED ACTUAL
  if [[ "$2" == "$3" ]]; then pass "$1"; else fail "$1" "expected: $2" "actual:   $3"; fi
}
expect_contains() { # NAME NEEDLE HAYSTACK
  if [[ "$3" == *"$2"* ]]; then pass "$1"; else fail "$1" "expected to contain: $2" "actual: $3"; fi
}

# --- The project's scripts next to a stand-in webOS CLI ---------------------
project="$work/project"
mkdir -p "$project/lt" "$project/node_modules/.bin" "$work/bin" "$work/bare/lt"
cp "$repo_root/lt/tv.sh" "$repo_root/lt/devmode-renew.sh" "$repo_root/lt/identity.json" "$project/lt/"
cp "$repo_root/lt/tv.sh" "$repo_root/lt/identity.json" "$work/bare/lt/"

token="0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
other_token="fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210"

# What `ares-novacom --run` prints (webOS CLI 3.2.5, lib/base/novacom.js): a
# line of its own, then the command's output.
cat > "$project/node_modules/.bin/ares-novacom" <<'STUB'
#!/usr/bin/env bash
echo "[Info] Set target device : tv"
echo "$*" >> "${STUB_CALLS:-/dev/null}"
if [[ " $* " == *" --getkey "* ]]; then exit "${STUB_GETKEY_EXIT:-0}"; fi
remote_command=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --run) remote_command="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "$remote_command" in
  *devmode_enabled*) printf '%s' "${STUB_TOKEN_OUTPUT-}" ;;
  *) printf 'ran: %s\n' "$remote_command" ;;
esac
STUB
printf '#!/usr/bin/env bash\nexit 0\n' > "$project/node_modules/.bin/ares-install"
cat > "$project/node_modules/.bin/ares-setup-device" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${STUB_SETUP_CALLS:-/dev/null}"
if [[ "${1:-}" == "--listfull" ]]; then echo "[]"; fi
STUB
printf '#!/usr/bin/env bash\necho "modelName : TEST"\n' > "$project/node_modules/.bin/ares-device"
chmod +x "$project/node_modules/.bin/"*

# `nc` decides whether the TV looks switched on; `osascript` records the
# notification instead of showing it.
cat > "$work/bin/nc" <<'STUB'
#!/usr/bin/env bash
exit "${STUB_NC_EXIT:-1}"
STUB
cat > "$work/bin/osascript" <<STUB
#!/usr/bin/env bash
echo notified >> "$work/notifications"
STUB
chmod +x "$work/bin/nc" "$work/bin/osascript"

# --- lt/tv.sh ---------------------------------------------------------------
out="$(STUB_TOKEN_OUTPUT="$token" "$project/lt/tv.sh" token)"
expect_eq "tv.sh token prints the token and nothing else" "$token" "$out"

out="$(STUB_TOKEN_OUTPUT="$token"$'\n' "$project/lt/tv.sh" token)"
expect_eq "tv.sh token copes with a trailing newline" "$token" "$out"

if out="$(STUB_TOKEN_OUTPUT="cat: can't open '/var/luna/preferences/devmode_enabled': No such file" \
  "$project/lt/tv.sh" token 2>"$work/stderr")"; then
  fail "tv.sh token fails when the TV has no token" "exit status 0, output: $out"
else
  expect_eq "tv.sh token fails when the TV has no token" "" "$out"
  expect_contains "tv.sh token says what went wrong" "Could not read" "$(cat "$work/stderr")"
fi

out="$("$project/lt/tv.sh" run 'echo hi')"
expect_eq "tv.sh run shows only the command's output" "ran: echo hi" "$out"

out="$("$project/lt/tv.sh" log 5)"
expect_contains "tv.sh log reads the app's own log first" \
  'f=/media/developer/apps/usr/palm/applications/lt.ytbereklamu.tv/storage/cobalt.log; [ -r "$f" ] || f=/tmp/cobalt-starterless.log; tail -n 5 "$f"' "$out"
expect_eq "tv.sh log shows only the command's output" "ran: " "${out:0:5}"

if out="$("$project/lt/tv.sh" log '5; reboot' 2>&1)"; then
  fail "tv.sh log refuses anything but a line count" "exit status 0, output: $out"
else
  expect_contains "tv.sh log refuses anything but a line count" "Usage" "$out"
fi

out="$("$work/bare/lt/tv.sh" help)"
expect_contains "tv.sh help works without the webOS CLI installed" "lt/tv.sh setup" "$out"

if out="$("$work/bare/lt/tv.sh" list 2>&1)"; then
  fail "tv.sh needs the webOS CLI for real commands" "exit status 0, output: $out"
else
  expect_contains "tv.sh needs the webOS CLI for real commands" "npm install" "$out"
fi

# setup: the address and the passphrase both come from the TV's screen.
setup() { # STATE_DIR NC_EXIT ARGS... -> runs `tv.sh setup ARGS`, output in $out, status in $status
  local state="$1" nc_exit="$2"
  shift 2
  status=0
  out="$(env -u YTLT_TV_HOST PATH="$work/bin:$PATH" YTLT_STATE_DIR="$state" STUB_NC_EXIT="$nc_exit" \
    STUB_CALLS="$work/novacom-calls" STUB_SETUP_CALLS="$work/setup-calls" \
    "$project/lt/tv.sh" setup "$@" 2>&1)" || status=$?
}

setup "$work/tv-state" 0
expect_eq "tv.sh setup without arguments is a usage error" "64" "$status"
expect_contains "and it says what it needs" "setup <TV_IP> <PASSPHRASE>" "$out"

setup "$work/tv-state" 0 ABC123
expect_eq "a passphrase alone is not enough before an address is remembered" "64" "$status"

setup "$work/tv-state" 0 'tv;reboot' ABC123
expect_eq "tv.sh setup refuses a malformed address" "64" "$status"
expect_contains "and names it" "Not a TV address" "$out"

setup "$work/tv-state" 1 10.0.0.6 ABC123
expect_eq "tv.sh setup fails when the TV does not answer" "3" "$status"
[[ ! -e "$work/tv-state/tv-host" ]] && pass "an address that did not answer is not remembered" \
  || fail "an address that did not answer is not remembered" "tv-host was written"

STUB_GETKEY_EXIT=1 setup "$work/tv-state" 0 10.0.0.7 ABC123
expect_eq "tv.sh setup fails when the TV does not hand out its key" "3" "$status"
expect_contains "and points at the Key Server switch" "Key Server is ON" "$out"
[[ ! -e "$work/tv-state/tv-host" ]] && pass "an address without a key is not remembered" \
  || fail "an address without a key is not remembered" "tv-host was written"

setup "$work/tv-state" 0 10.0.0.5 ABC123
expect_eq "tv.sh setup succeeds with an address and a passphrase" "0" "$status"
expect_eq "tv.sh setup remembers the TV's address" "10.0.0.5" "$(cat "$work/tv-state/tv-host")"
expect_contains "tv.sh setup registers the TV under that address" "host=10.0.0.5" "$(cat "$work/setup-calls")"
expect_contains "tv.sh setup fetches the key with the passphrase" "--getkey --passphrase ABC123" "$(cat "$work/novacom-calls")"

setup "$work/tv-state" 0 XYZ789
expect_eq "later the passphrase alone is enough" "0" "$status"
expect_contains "the remembered address is used again" "host=10.0.0.5" "$(tail -n 2 "$work/setup-calls")"
expect_contains "with the new passphrase" "--getkey --passphrase XYZ789" "$(tail -n 1 "$work/novacom-calls")"

# --- lt/devmode-renew.sh ----------------------------------------------------
cat > "$work/server.py" <<'PY'
import http.server
import sys
import urllib.parse

log_path, port_path = sys.argv[1], sys.argv[2]


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        with open(log_path, "a", encoding="utf-8") as handle:
            handle.write(self.path + "\n")
        path = urllib.parse.urlsplit(self.path).path
        if path == "/ok":
            status, body = 200, b'{"result":"success","errorCode":"200","errorMsg":"GNL"}'
        elif path == "/refused":
            status, body = 200, b'{"result":"fail","errorCode":"500","errorMsg":"session"}'
        else:
            status, body = 404, b"not found"
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *arguments):
        pass


server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
with open(port_path, "w", encoding="utf-8") as handle:
    handle.write(str(server.server_address[1]))
server.serve_forever()
PY
python3 "$work/server.py" "$work/requests" "$work/port" &
server_pid=$!
for _ in $(seq 1 50); do
  [[ -s "$work/port" ]] && break
  sleep 0.1
done
port="$(cat "$work/port")"

# renew STATE_DIR ANSWER NC_EXIT TOKEN_OUTPUT -> prints the log, returns the exit status
# The TV's address comes from $tv_host_setting: "env" (YTLT_TV_HOST), "file"
# (what `tv.sh setup` remembered) or "none".
tv_host_setting="env"
renew() {
  local host_args=(-u YTLT_TV_HOST)
  rm -f "$1/tv-host"
  case "$tv_host_setting" in
    env) host_args=(YTLT_TV_HOST=tv.test) ;;
    file) mkdir -p "$1" && echo "tv.test" > "$1/tv-host" ;;
  esac
  env "${host_args[@]}" PATH="$work/bin:$PATH" YTLT_STATE_DIR="$1" YTLT_RENEW_RETRIES=0 \
    YTLT_RENEW_ENDPOINT="http://127.0.0.1:$port/$2" STUB_NC_EXIT="$3" STUB_TOKEN_OUTPUT="$4" \
    "$project/lt/devmode-renew.sh"
}
status_of() { # runs renew, stores its output in $out and its exit status in $status
  status=0
  out="$(renew "$@")" || status=$?
}

state="$work/state-a"
status_of "$state" ok 0 "$token"
expect_eq "renewal succeeds with the TV on" "0" "$status"
expect_eq "renewal remembers the TV's token" "$token" "$(cat "$state/devmode-token")"
expect_contains "renewal sends that token to the server" "sessionToken=$token" "$(tail -n 1 "$work/requests")"
[[ -s "$state/last-success" ]] && pass "renewal records the success" \
  || fail "renewal records the success" "no last-success file"
expect_eq "the remembered token is private" "600" "$(stat -f '%Lp' "$state/devmode-token")"

status_of "$state" ok 1 ""
expect_eq "renewal works from the remembered token while the TV is off" "0" "$status"
expect_contains "it is the remembered token that is sent" "sessionToken=$token" "$(tail -n 1 "$work/requests")"

status_of "$state" ok 0 "$other_token"
expect_eq "a new token on the TV replaces the remembered one" "$other_token" "$(cat "$state/devmode-token")"

status_of "$state" ok 0 "cat: can't open file"
expect_eq "an unreadable token keeps the remembered one" "$other_token" "$(cat "$state/devmode-token")"
expect_contains "and the log says so" "could not be read" "$out"
expect_eq "and renewal still succeeds" "0" "$status"

tv_host_setting="none"
status_of "$state" ok 0 "$token"
expect_eq "without a known TV address the remembered token is kept" "$other_token" "$(cat "$state/devmode-token")"
expect_eq "and renewal still succeeds" "0" "$status"

tv_host_setting="file"
status_of "$state" ok 0 "$token"
expect_eq "the address remembered by tv.sh setup is used" "$token" "$(cat "$state/devmode-token")"
tv_host_setting="env"
status_of "$state" ok 0 "$other_token"

status_of "$state" refused 1 ""
expect_eq "a refusal from the server is exit status 5" "5" "$status"

status_of "$state" missing 1 ""
expect_eq "an HTTP error is exit status 4" "4" "$status"
expect_contains "an HTTP error is not reported as unreachable" "answered with an error" "$out"

status_of "$work/state-empty" ok 1 ""
expect_eq "no token and no TV is exit status 3" "3" "$status"

rm -f "$work/notifications"
status_of "$state" refused 1 ""
[[ ! -e "$work/notifications" ]] && pass "a single bad day shows no notification" \
  || fail "a single bad day shows no notification" "osascript was called"
echo $(($(date +%s) - 8 * 24 * 3600)) > "$state/last-success"
status_of "$state" refused 1 ""
[[ -e "$work/notifications" ]] && pass "a week of failures shows a notification" \
  || fail "a week of failures shows a notification" "osascript was not called"

if [[ $failures -gt 0 ]]; then
  printf '\n%d test(s) failed\n' "$failures"
  exit 1
fi
printf '\nall tests passed\n'
