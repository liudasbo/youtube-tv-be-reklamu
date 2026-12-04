#!/usr/bin/env bash
# Install (or refresh) the daily Developer Mode renewal on this Mac. Run once
# after `lt/tv.sh setup`, and again whenever Developer Mode was switched off
# and on (that issues a new session token).
#
#   lt/install-autorenew.sh            install and run once
#   lt/install-autorenew.sh --remove   uninstall
#
# What it sets up:
#   ~/.config/youtube-tv-be-reklamu/renew.sh        standalone copy of the renewal script
#   ~/.config/youtube-tv-be-reklamu/devmode-token   the session token (private)
#   ~/Library/LaunchAgents/lt.ytbereklamu.devmode-renew.plist   runs it daily
#   ~/Library/Logs/youtube-tv-be-reklamu-devmode.log
#
# The copy lives outside the Desktop folder on purpose: background jobs are not
# allowed to read files on the Desktop without an extra macOS permission.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
label="lt.ytbereklamu.devmode-renew"
state_dir="$HOME/.config/youtube-tv-be-reklamu"
plist="$HOME/Library/LaunchAgents/$label.plist"
log_file="$HOME/Library/Logs/youtube-tv-be-reklamu-devmode.log"
domain="gui/$(id -u)"

if [[ "${1:-}" == "--remove" ]]; then
  launchctl bootout "$domain/$label" 2>/dev/null || true
  rm -f "$plist" "$state_dir/renew.sh"
  echo "Daily renewal removed. The token file and log were left in place."
  exit 0
fi

# Read the token from the TV now (the TV must be on) and renew once by hand.
"$repo_root/lt/devmode-renew.sh"

mkdir -p "$state_dir" "$(dirname "$plist")" "$(dirname "$log_file")"
install -m 700 "$repo_root/lt/devmode-renew.sh" "$state_dir/renew.sh"

cat > "$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$state_dir/renew.sh</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>YTLT_STATE_DIR</key>
    <string>$state_dir</string>
  </dict>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>19</integer>
    <key>Minute</key>
    <integer>30</integer>
  </dict>
  <key>StandardOutPath</key>
  <string>$log_file</string>
  <key>StandardErrorPath</key>
  <string>$log_file</string>
</dict>
</plist>
PLIST

launchctl bootout "$domain/$label" 2>/dev/null || true
launchctl bootstrap "$domain" "$plist"
echo "Daily renewal installed ($label, every day at 19:30 or at the next wake)."
echo "Log: $log_file"
