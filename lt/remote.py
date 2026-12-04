#!/usr/bin/env python3
"""Drive the TV like its remote control and take screenshots, over the home network.

Run through lt/remote.sh (it provides the Python environment):

  lt/remote.sh STEP [STEP ...]

  pair                    show the Allow prompt on the TV and remember the key
  fg                      print the id of the app in the foreground
  apps[:REGEX]            list installed apps whose id or title matches REGEX
  launch:ID[:JSON]        launch an app (optional launch parameters as JSON)
  btn:NAME[*N][@SECS]     press a remote button N times, SECS apart (default 0.45)
  sleep:SECS
  shot:NAME               save a screenshot to output/shots/NAME.jpg
  req:URI[:JSON]          raw request to the TV's control service

Pairing is the TV's own mechanism: someone presses Allow on the TV once and the
TV hands out a key, kept in ~/.config/youtube-tv-be-reklamu/tv-remote-key.json.
Every step except `pair` refuses to run without that key, so the prompt never
appears on the screen by surprise.

Key presses can get lost on the way. Take a screenshot and look at where the
focus is before every ENTER.
"""
import asyncio
import json
import os
import re
import ssl
import sys
import urllib.request

from bscpylgtv import WebOsClient
from bscpylgtv.manifest import MANIFEST

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STATE_DIR = os.environ.get("YTLT_STATE_DIR") or os.path.expanduser(
    "~/.config/youtube-tv-be-reklamu"
)
KEY_FILE = os.path.join(STATE_DIR, "tv-remote-key.json")
SHOTS_DIR = os.path.join(REPO_ROOT, "output", "shots")
HOST_FILE = os.path.join(STATE_DIR, "tv-host")
NAME_FILE = os.path.join(STATE_DIR, "tv-remote-name")
DEFAULT_NAME = "YT be reklamu (Mac)"


def read_setting(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read().strip()
    except FileNotFoundError:
        return ""


def tv_host():
    """The TV's address: YTLT_TV_HOST, or the one `lt/tv.sh setup` remembered."""
    host = os.environ.get("YTLT_TV_HOST") or read_setting(HOST_FILE)
    if not host:
        raise SystemExit(
            "The TV's address is not known yet. Run `lt/tv.sh setup <TV_IP> "
            "<PASSPHRASE>` first, or set YTLT_TV_HOST."
        )
    return host


def manifest():
    """What this Mac asks the TV for.

    The library's stock manifest carries a signature that newer LG firmware
    refuses. The same permissions without the signature block are accepted
    after the on-screen Allow prompt. The name is kept next to the key, so
    later runs introduce themselves exactly as they did when Allow was pressed.
    """
    return {
        "manifestVersion": 1,
        "appVersion": "1.0",
        "deviceName": read_setting(NAME_FILE) or DEFAULT_NAME,
        "permissions": MANIFEST["permissions"],
    }


class KeyStore:
    """The key store the library expects, backed by one private JSON file."""

    def _load(self):
        try:
            with open(KEY_FILE, encoding="utf-8") as handle:
                return json.load(handle)
        except FileNotFoundError:
            return {}

    async def set_key(self, key, value):
        data = self._load()
        data[key] = value
        os.makedirs(STATE_DIR, mode=0o700, exist_ok=True)
        descriptor = os.open(KEY_FILE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(descriptor, "w", encoding="utf-8") as handle:
            json.dump(data, handle)

    async def get_key(self, key):
        return self._load().get(key)

    async def list_keys(self):
        return self._load()


def download(uri, destination):
    # The TV serves screenshots with its own self-signed certificate.
    context = ssl.create_default_context()
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    with urllib.request.urlopen(uri, context=context, timeout=15) as response:
        data = response.read()
    with open(destination, "wb") as handle:
        handle.write(data)


async def run(steps):
    client = await WebOsClient.create(tv_host(), storage=KeyStore(), states=[])
    client.manifest = manifest()
    paired = client.client_key is not None
    if not paired and steps[0] != "pair":
        raise SystemExit(
            "Not paired with the TV yet. Run `lt/remote.sh pair` while someone "
            "is at the TV to press Allow."
        )
    # Without a key the TV waits for someone to press Allow.
    await asyncio.wait_for(client.connect(), timeout=20 if paired else 150)
    try:
        for step in steps:
            name, _, argument = step.partition(":")
            if name == "pair":
                if not paired and not read_setting(NAME_FILE):
                    with open(NAME_FILE, "w", encoding="utf-8") as handle:
                        handle.write(client.manifest["deviceName"] + "\n")
                print("already paired" if paired else "paired")
            elif name == "fg":
                print("fg:", await client.get_current_app())
            elif name == "apps":
                pattern = re.compile(argument or ".", re.I)
                for app in await client.get_apps():
                    if pattern.search(app.get("id", "")) or pattern.search(
                        app.get("title", "")
                    ):
                        print(app.get("id"), "|", app.get("title"))
            elif name == "launch":
                app_id, _, params = argument.partition(":")
                if params:
                    result = await client.launch_app_with_params(
                        app_id, json.loads(params)
                    )
                else:
                    result = await client.launch_app(app_id)
                print("launch:", app_id, result.get("returnValue"))
            elif name == "btn":
                match = re.fullmatch(
                    r"([A-Z0-9_]+)(?:\*(\d+))?(?:@([\d.]+))?", argument
                )
                if not match:
                    raise SystemExit(f"bad btn step: {step}")
                key = match.group(1)
                count = int(match.group(2) or 1)
                pause = float(match.group(3) or 0.45)
                for _ in range(count):
                    await client.button(key)
                    await asyncio.sleep(pause)
            elif name == "sleep":
                await asyncio.sleep(float(argument))
            elif name == "shot":
                if not re.fullmatch(r"[A-Za-z0-9._-]+", argument):
                    raise SystemExit(f"bad screenshot name: {argument!r}")
                os.makedirs(SHOTS_DIR, exist_ok=True)
                result = await client.take_screenshot()
                destination = os.path.join(SHOTS_DIR, f"{argument}.jpg")
                await asyncio.get_running_loop().run_in_executor(
                    None, download, result["imageUri"], destination
                )
                print("shot:", destination)
            elif name == "req":
                uri, _, payload = argument.partition(":")
                result = await client.request(
                    uri, json.loads(payload) if payload else None
                )
                print(json.dumps(result, ensure_ascii=False))
            else:
                raise SystemExit(f"unknown step: {step}")
    finally:
        await client.disconnect()


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] in ("help", "-h", "--help"):
        print(__doc__.strip())
        sys.exit(0 if len(sys.argv) >= 2 else 64)
    try:
        asyncio.run(run(sys.argv[1:]))
    except SystemExit:
        raise
    except Exception as error:  # one line is enough; the caller reads stdout
        print(f"ERROR {type(error).__name__}: {error}")
        sys.exit(1)
