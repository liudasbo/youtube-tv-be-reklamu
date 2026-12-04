#!/usr/bin/env python3
"""Say what the TV actually played: codec, resolution, bit depth and HDR.

The engine writes a few lines per video into its log on the TV. This reads
them and answers the question that matters: did a video really reach 4K with
HDR on the screen, or did the player quietly fall back to something lower?

  lt/tv.sh playback                    read the log from the TV and report
  python3 lt/playback_report.py FILE   report on a saved log
  ... --require-4k-hdr                 exit 1 unless a 4K HDR video played

Exit codes: 0 report printed (and the requirement met, if asked for),
1 requirement not met, 2 the log holds no playback at all.

The engine logs at most about 128 of these lines per start, so restart the app
before a test that has to be measured.
"""
from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field

LINE = re.compile(r"\[YTAF shared A/V monotonic_us=\d+\] (.*)")
SELECTED = re.compile(
    r"selected shared (\w+)\+(\w+) backend mode=(\d+) size=(\d+)x(\d+) "
    r"bits=(\d+) transfer=(\d+)"
)
LOAD = re.compile(
    r"load generation=(\d+) codec=(\w+) size=(\d+)x(\d+) bits=(\d+) hdr=([01])\b"
)
LOAD_COMPLETED = re.compile(r"load-completed generation=(\d+)")
HDR_METADATA = re.compile(r"HDR metadata generation=(\d+) accepted=([01])\b")
HDR_AUTO = re.compile(r"HDR metadata unavailable generation=(\d+);")
FIRST_FRAME = re.compile(r"first-frame generation=(\d+)\b")
RESOLUTION_CHANGE = re.compile(
    r"resolution-change generation=(\d+) old=\d+x\d+ new=(\d+)x(\d+)\b"
)
ERROR = re.compile(r"error: (.*)")
LEGACY = re.compile(r"existing backend \(")

# Starboard's SbMediaTransferId values for the two HDR transfer functions.
TRANSFER_PQ = 16
TRANSFER_HLG = 18


@dataclass
class Session:
    """One video load, as the engine reported it."""

    generation: int
    codec: str
    width: int
    height: int
    bits: int
    hdr: bool
    audio: str | None = None
    transfer: int | None = None
    max_width: int = 0
    max_height: int = 0
    loaded: bool = False
    first_frame: bool = False
    # "accepted" / "rejected": the TV's answer to the HDR metadata it was sent.
    # "auto": no metadata in the stream, the TV detects HDR from the video itself.
    # "none": nothing was reported.
    hdr_metadata: str = "none"
    errors: list[str] = field(default_factory=list)

    @property
    def hdr_label(self) -> str:
        if not self.hdr:
            return "SDR"
        if self.transfer == TRANSFER_PQ:
            return "HDR10 (PQ)"
        if self.transfer == TRANSFER_HLG:
            return "HLG"
        return "HDR"


def parse_sessions(log_text: str) -> list[Session]:
    sessions: list[Session] = []
    by_generation: dict[int, Session] = {}
    selected: tuple[str, int] | None = None

    for raw_line in log_text.splitlines():
        line = LINE.search(raw_line)
        if not line:
            continue
        message = line.group(1)

        match = SELECTED.match(message)
        if match:
            selected = (match.group(2), int(match.group(7)))
            continue

        match = LOAD.match(message)
        if match:
            session = Session(
                generation=int(match.group(1)),
                codec=match.group(2),
                width=int(match.group(3)),
                height=int(match.group(4)),
                bits=int(match.group(5)),
                hdr=match.group(6) == "1",
            )
            session.max_width, session.max_height = session.width, session.height
            if selected:
                session.audio, session.transfer = selected
            sessions.append(session)
            by_generation[session.generation] = session
            continue

        match = LOAD_COMPLETED.match(message)
        if match:
            session = by_generation.get(int(match.group(1)))
            if session:
                session.loaded = True
            continue

        match = HDR_METADATA.match(message)
        if match:
            session = by_generation.get(int(match.group(1)))
            if session:
                session.hdr_metadata = (
                    "accepted" if match.group(2) == "1" else "rejected"
                )
            continue

        match = HDR_AUTO.match(message)
        if match:
            session = by_generation.get(int(match.group(1)))
            if session and session.hdr_metadata == "none":
                session.hdr_metadata = "auto"
            continue

        match = FIRST_FRAME.match(message)
        if match:
            session = by_generation.get(int(match.group(1)))
            if session:
                session.first_frame = True
            continue

        match = RESOLUTION_CHANGE.match(message)
        if match:
            session = by_generation.get(int(match.group(1)))
            if session:
                session.max_width = max(session.max_width, int(match.group(2)))
                session.max_height = max(session.max_height, int(match.group(3)))
            continue

        match = ERROR.match(message)
        if match and sessions:
            sessions[-1].errors.append(match.group(1).strip())

    return sessions


def count_legacy_selections(log_text: str) -> int:
    """Videos handed to the older playback path, which logs no details."""
    count = 0
    for raw_line in log_text.splitlines():
        line = LINE.search(raw_line)
        if line and LEGACY.match(line.group(1)):
            count += 1
    return count


def meets_4k_hdr(session: Session) -> bool:
    """A 4K HDR picture verifiably reached the screen in this session."""
    return (
        session.hdr
        and session.bits >= 10
        and session.max_width >= 3840
        and session.max_height >= 2160
        and session.loaded
        and session.first_frame
        and session.hdr_metadata in ("accepted", "auto")
        and not session.errors
    )


def describe(session: Session) -> str:
    size = f"{session.width}x{session.height}"
    if (session.max_width, session.max_height) != (session.width, session.height):
        size += f" -> {session.max_width}x{session.max_height}"
    audio = f"+{session.audio}" if session.audio else ""
    state = []
    state.append("loaded" if session.loaded else "NOT loaded")
    state.append("picture shown" if session.first_frame else "no picture yet")
    if session.hdr:
        state.append(
            {
                "accepted": "TV accepted HDR metadata",
                "rejected": "TV REJECTED HDR metadata",
                "auto": "TV detects HDR from the stream",
                "none": "no HDR confirmation",
            }[session.hdr_metadata]
        )
    for error in session.errors:
        state.append(f"ERROR: {error}")
    verdict = "  <- 4K HDR" if meets_4k_hdr(session) else ""
    return (
        f"#{session.generation}: {session.codec}{audio} {size}, "
        f"{session.bits}-bit, {session.hdr_label}; " + ", ".join(state) + verdict
    )


def main(arguments: list[str], stdin=sys.stdin) -> int:
    parser = argparse.ArgumentParser(
        description="Report what the TV played, from the engine log."
    )
    parser.add_argument("file", nargs="?", help="saved log (default: standard input)")
    parser.add_argument(
        "--require-4k-hdr",
        action="store_true",
        help="exit 1 unless at least one 4K HDR video verifiably played",
    )
    options = parser.parse_args(arguments)

    if options.file:
        with open(options.file, encoding="utf-8", errors="replace") as handle:
            log_text = handle.read()
    else:
        log_text = stdin.read()

    sessions = parse_sessions(log_text)
    legacy = count_legacy_selections(log_text)
    if not sessions:
        print("No playback found in the engine log.")
        if legacy:
            print(
                f"{legacy} video(s) used the older playback path, "
                "which logs no details."
            )
        print("Restart the app, play a video for a minute, then run this again.")
        return 2

    for session in sessions:
        print(describe(session))
    if legacy:
        print(
            f"({legacy} more video(s) used the older playback path, "
            "which logs no details.)"
        )

    best = max(sessions, key=lambda s: (s.max_width * s.max_height, s.hdr))
    reached = any(meets_4k_hdr(session) for session in sessions)
    print(
        f"Highest picture: {best.max_width}x{best.max_height} {best.hdr_label} "
        f"({best.codec})"
    )
    print("4K HDR: YES" if reached else "4K HDR: NO")
    if options.require_4k_hdr and not reached:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
