#!/usr/bin/env bash
# Remote control and screenshots of the TV from the Mac; see lt/remote.py for
# the steps (`lt/remote.sh help`). The first run sets up a private Python
# environment with the TV control library in ~/.config/youtube-tv-be-reklamu,
# outside the temporary folders that macOS clears on restart.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
state_dir="${YTLT_STATE_DIR:-$HOME/.config/youtube-tv-be-reklamu}"
venv="$state_dir/remote-venv"
library="bscpylgtv==0.5.5"

if [[ ! -x "$venv/bin/python" ]] || ! "$venv/bin/python" -c 'import bscpylgtv' >/dev/null 2>&1; then
  python_bin=""
  for candidate in /opt/homebrew/bin/python3.13 /opt/homebrew/bin/python3.12 /opt/homebrew/bin/python3 /usr/bin/python3; do
    if [[ -x "$candidate" ]]; then
      python_bin="$candidate"
      break
    fi
  done
  if [[ -z "$python_bin" ]]; then
    echo "No Python 3 found on this Mac." >&2
    exit 2
  fi
  mkdir -p "$state_dir"
  chmod 700 "$state_dir"
  echo "Setting up the TV control library (first run only)..." >&2
  rm -rf "$venv"
  "$python_bin" -m venv "$venv"
  "$venv/bin/python" -m pip install --quiet --disable-pip-version-check "$library" >&2
fi

exec "$venv/bin/python" "$repo_root/lt/remote.py" "$@"
