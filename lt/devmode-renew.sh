#!/usr/bin/env bash
# Extend the TV's Developer Mode session, the same thing the EXTEND button in
# LG's Developer Mode app does. LG limits the session (about 1000 hours) and
# removes every sideloaded app when it runs out, so this runs once a day from a
# LaunchAgent (see lt/install-autorenew.sh). Safe to run by hand at any time.
#
# The session token is read from the TV when it is reachable and remembered in
# a private file, so renewal also works while the TV is off.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
state_dir="${YTLT_STATE_DIR:-$HOME/.config/youtube-tv-be-reklamu}"
token_file="$state_dir/devmode-token"
last_success_file="$state_dir/last-success"
endpoint="${YTLT_RENEW_ENDPOINT:-https://developer.lge.com/secure/ResetDevModeSession.dev}"
# The TV's address: remembered by `lt/tv.sh setup`, or given in YTLT_TV_HOST.
host="${YTLT_TV_HOST:-}"
if [[ -z "$host" && -s "$state_dir/tv-host" ]]; then
  host="$(tr -d '[:space:]' < "$state_dir/tv-host")"
fi
retries="${YTLT_RENEW_RETRIES:-3}"
overdue_seconds=$((7 * 24 * 3600))

mkdir -p "$state_dir"
chmod 700 "$state_dir"

log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

# One failed day is normal (Mac offline, LG's server down). A week of failures
# is not: say so on screen, because nobody reads the log and the app would
# otherwise vanish from the TV without warning a few weeks later.
warn_if_overdue() {
  local last=0
  if [[ -s "$last_success_file" ]]; then
    last="$(tr -dc '0-9' < "$last_success_file")"
  fi
  if [[ -n "$last" && "$last" -gt 0 && $(($(date +%s) - last)) -gt $overdue_seconds ]]; then
    osascript -e 'display notification "Jau savaitę nepavyksta pratęsti televizoriaus kūrėjo režimo. Jam pasibaigus programa dings iš televizoriaus." with title "YT be reklamų"' >/dev/null 2>&1 || true
    log "Renewal has been failing for more than a week."
  fi
}

# Refresh the remembered token if the TV answers. The token changes whenever
# Developer Mode is switched off and on again. Skipped when this runs as the
# standalone copy installed by lt/install-autorenew.sh (no project next to it).
if [[ -n "$host" && -x "$repo_root/lt/tv.sh" ]] && nc -z -G 3 "$host" 9922 >/dev/null 2>&1; then
  # Keep the one line that is a token: the webOS CLI prints a line of its own
  # before the command's output.
  if fresh="$("$repo_root/lt/tv.sh" token 2>/dev/null \
    | tr -d '\r' | grep -E '^[A-Za-z0-9+/=_-]{16,}$' | tail -n 1)" \
    && [[ -n "$fresh" ]]; then
    (umask 077 && printf '%s\n' "$fresh" > "$token_file")
  else
    log "TV reachable but its session token could not be read; using the remembered one."
  fi
fi

if [[ ! -s "$token_file" ]]; then
  log "No Developer Mode session token yet. Turn the TV on and run this again."
  exit 3
fi
token="$(tr -d '[:space:]' < "$token_file")"

# Retries cover the minutes after the Mac wakes up, when the network is not
# back yet.
if response="$(curl -fsS --max-time 30 --retry "$retries" --retry-delay 15 --retry-all-errors \
  --get --data-urlencode "sessionToken=$token" "$endpoint" 2>&1)"; then
  :
else
  status=$?
  if [[ $status -eq 22 ]]; then
    log "LG's developer server answered with an error; will try again next time. ($response)"
  else
    log "Could not reach LG's developer server; will try again next time. ($response)"
  fi
  warn_if_overdue
  exit 4
fi

if printf '%s' "$response" | grep -q '"result"[[:space:]]*:[[:space:]]*"success"'; then
  date +%s > "$last_success_file"
  log "Developer Mode session extended."
else
  log "LG's server did not confirm the extension: $response"
  warn_if_overdue
  exit 5
fi
