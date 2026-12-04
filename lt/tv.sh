#!/usr/bin/env bash
# Talk to the TV over the home network. The TV must have LG's Developer Mode
# app installed with "Dev Mode Status" ON. Run on the Mac:
#
#   lt/tv.sh setup <TV_IP> <PASSPHRASE>
#                                register the TV and fetch its key ("Key Server" ON;
#                                the app shows both the address and the passphrase)
#   lt/tv.sh info                TV model, firmware and platform
#   lt/tv.sh install [IPK]       install the app (default: newest package in output/)
#   lt/tv.sh launch              start the app
#   lt/tv.sh play <VIDEO_ID>     start the app directly on a YouTube video
#   lt/tv.sh close               stop the app
#   lt/tv.sh list                apps installed through Developer Mode
#   lt/tv.sh log [LINES]         tail of the engine log on the TV
#   lt/tv.sh playback [--require-4k-hdr]
#                                what the TV really played: codec, resolution, HDR
#   lt/tv.sh run '<COMMAND>'     run a shell command in the TV's developer jail
#   lt/tv.sh remove              uninstall the app
#   lt/tv.sh token               print the Developer Mode session token
#
# `setup` remembers the TV's address in ~/.config/youtube-tv-be-reklamu/tv-host
# for the other tools; YTLT_TV_HOST overrides it.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bin="$repo_root/node_modules/.bin"
state_dir="${YTLT_STATE_DIR:-$HOME/.config/youtube-tv-be-reklamu}"
host_file="$state_dir/tv-host"
device="${YTLT_TV_DEVICE:-tv}"

usage() {
  # The comment block at the top of this file is the help text.
  awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"
}

# Run a command in the TV's developer shell and print only what that command
# printed. The webOS CLI writes a line of its own ("[Info] Set target device")
# to standard output first; anything that reads the output must not see it.
tv_run() {
  "$bin/ares-novacom" --device "$device" --run "$1" \
    | sed -e '1{' -e '/\[Info\] Set target device/d' -e '}'
}

# The engine's log. An app installed through Developer Mode keeps it in its own
# storage folder, the only place the developer shell can read; /tmp is where a
# rooted TV has it. Prints the shell snippet that sets $f to whichever exists.
engine_log() {
  printf 'f=/media/developer/apps/usr/palm/applications/%s/storage/cobalt.log; [ -r "$f" ] || f=/tmp/cobalt-starterless.log; ' "$app_id"
}

newest_package() {
  # Newest release package; a -devel package only if there is no release one.
  local newest="" candidate pattern
  for pattern in "_arm.ipk" "_arm-devel.ipk"; do
    for candidate in "$repo_root"/output/"${app_id}"_*"$pattern"; do
      [[ -f "$candidate" ]] || continue
      if [[ -z "$newest" || "$candidate" -nt "$newest" ]]; then
        newest="$candidate"
      fi
    done
    [[ -z "$newest" ]] || break
  done
  printf '%s' "$newest"
}

command="${1:-}"
shift || true

case "$command" in
  -h | --help | help | "")
    usage
    exit 0
    ;;
esac

if [[ ! -x "$bin/ares-install" ]]; then
  echo "webOS CLI tools are missing. Run 'npm install' in $repo_root first." >&2
  exit 2
fi
app_id="$(jq -r '.id' "$repo_root/lt/identity.json")"

case "$command" in
  setup)
    # The address may be left out once it has been remembered.
    if [[ $# -ge 2 ]]; then
      host="$1"
      passphrase="$2"
    else
      host="${YTLT_TV_HOST:-}"
      if [[ -z "$host" && -s "$host_file" ]]; then
        host="$(tr -d '[:space:]' < "$host_file")"
      fi
      passphrase="${1:-}"
    fi
    if [[ -z "$host" || -z "$passphrase" ]]; then
      echo "Usage: lt/tv.sh setup <TV_IP> <PASSPHRASE>" >&2
      echo "Both are shown on the TV, in the Developer Mode app." >&2
      exit 64
    fi
    if [[ ! "$host" =~ ^[A-Za-z0-9._:-]+$ ]]; then
      echo "Not a TV address: $host" >&2
      exit 64
    fi
    if ! nc -z -G 3 "$host" 9922 >/dev/null 2>&1; then
      echo "The TV at $host does not answer on port 9922." >&2
      echo "Check that it is on and that Dev Mode Status is ON in the Developer Mode app." >&2
      exit 3
    fi
    # Register the TV, or update the entry if it is already registered.
    if "$bin/ares-setup-device" --listfull 2>/dev/null \
      | jq -e --arg name "$device" 'any(.[]; .name == $name)' >/dev/null 2>&1; then
      "$bin/ares-setup-device" --modify "$device" -i "host=$host" -i "port=9922" -i "username=prisoner"
    else
      "$bin/ares-setup-device" --add "$device" -i "host=$host" -i "port=9922" -i "username=prisoner"
    fi
    "$bin/ares-setup-device" --default "$device"
    if ! "$bin/ares-novacom" --device "$device" --getkey --passphrase "$passphrase"; then
      echo "Could not fetch the TV's key. Check that Key Server is ON in the Developer Mode app" >&2
      echo "and that the passphrase is typed exactly as shown (capital and small letters differ)." >&2
      exit 3
    fi
    mkdir -p "$state_dir"
    chmod 700 "$state_dir"
    printf '%s\n' "$host" > "$host_file"
    "$bin/ares-device" --system-info --device "$device"
    ;;
  info)
    "$bin/ares-device" --system-info --device "$device"
    ;;
  install)
    package="${1:-$(newest_package)}"
    if [[ -z "$package" || ! -f "$package" ]]; then
      echo "No package to install. Build one with lt/package.sh first." >&2
      exit 3
    fi
    python3 "$repo_root/lt/verify-ipk.py" "$package"
    "$bin/ares-install" --device "$device" "$package"
    ;;
  launch)
    "$bin/ares-launch" --device "$device" "$app_id"
    ;;
  play)
    video_id="${1:-}"
    if [[ ! "$video_id" =~ ^[A-Za-z0-9_-]{11}$ ]]; then
      echo "Usage: lt/tv.sh play <VIDEO_ID>   (the 11 characters after v= in a YouTube link)" >&2
      exit 64
    fi
    "$bin/ares-launch" --device "$device" --params "{\"contentTarget\":\"v=$video_id\"}" "$app_id"
    ;;
  close)
    "$bin/ares-launch" --device "$device" --close "$app_id"
    ;;
  list)
    "$bin/ares-install" --device "$device" --list
    ;;
  log)
    lines="${1:-80}"
    if [[ ! "$lines" =~ ^[0-9]+$ ]]; then
      echo "Usage: lt/tv.sh log [LINES]" >&2
      exit 64
    fi
    tv_run "$(engine_log)tail -n $lines \"\$f\""
    ;;
  playback)
    # The engine's own account of what it sent to the screen, so "4K HDR works"
    # is a measurement and not an impression.
    tv_run "$(engine_log)grep -a 'YTAF shared A/V' \"\$f\" | tail -n 400 || true" \
      | python3 "$repo_root/lt/playback_report.py" "$@"
    ;;
  run)
    if [[ $# -lt 1 ]]; then
      echo "Usage: lt/tv.sh run '<COMMAND>'" >&2
      exit 64
    fi
    tv_run "$1"
    ;;
  remove)
    "$bin/ares-install" --device "$device" --remove "$app_id"
    ;;
  token)
    # Print the token alone, so that scripts can use the output as it is.
    if ! session_token="$(tv_run "cat /var/luna/preferences/devmode_enabled" \
      | tr -d '\r' | grep -E '^[A-Za-z0-9+/=_-]{16,}$' | tail -n 1)" \
      || [[ -z "$session_token" ]]; then
      echo "Could not read the Developer Mode session token from the TV." >&2
      echo "Check that Dev Mode Status is ON and that 'lt/tv.sh setup' has been run." >&2
      exit 3
    fi
    printf '%s\n' "$session_token"
    ;;
  *)
    echo "Unknown command: $command" >&2
    usage >&2
    exit 64
    ;;
esac
