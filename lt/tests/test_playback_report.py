"""Tests for lt/playback_report.py.

The sample lines follow the format strings in
cobalt-platform/webos/arm/starfish_av_components.cc (Trace / TraceEssential).

Run:  python3 lt/tests/test_playback_report.py
"""
import io
import os
import sys
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import playback_report as report  # noqa: E402

PREFIX = "[YTAF shared A/V monotonic_us={}] "


def log(*messages):
    return "".join(
        PREFIX.format(1000 + index) + message + "\n"
        for index, message in enumerate(messages)
    )


LOAD_TAIL = " target_us=0 audio_us=0 video_us=0 epoch_us=0 discard_samples=0"

UHD_HDR10 = log(
    "selected shared AV1+Opus backend mode=3 size=3840x2160 bits=10 transfer=16",
    "load generation=1 codec=AV1 size=3840x2160 bits=10 hdr=1" + LOAD_TAIL,
    "load-completed generation=1",
    "HDR metadata generation=1 accepted=1",
    "first-frame generation=1 native_ns=5 presentation_us=5",
)

FULL_HD_SDR = log(
    "selected shared H264+Opus backend mode=3 size=1920x1080 bits=8 transfer=1",
    "load generation=1 codec=H264 size=1920x1080 bits=8 hdr=0" + LOAD_TAIL,
    "load-completed generation=1",
    "first-frame generation=1 native_ns=5 presentation_us=5",
)


def run_main(text, *arguments):
    output = io.StringIO()
    with redirect_stdout(output):
        code = report.main(list(arguments), io.StringIO(text))
    return code, output.getvalue()


class ParseSessions(unittest.TestCase):
    def test_4k_hdr10_session_is_read_completely(self):
        (session,) = report.parse_sessions(UHD_HDR10)
        self.assertEqual(session.generation, 1)
        self.assertEqual(session.codec, "AV1")
        self.assertEqual(session.audio, "Opus")
        self.assertEqual((session.width, session.height), (3840, 2160))
        self.assertEqual(session.bits, 10)
        self.assertTrue(session.hdr)
        self.assertEqual(session.transfer, 16)
        self.assertTrue(session.loaded)
        self.assertTrue(session.first_frame)
        self.assertEqual(session.hdr_metadata, "accepted")
        self.assertEqual(session.hdr_label, "HDR10 (PQ)")
        self.assertTrue(report.meets_4k_hdr(session))

    def test_hlg_is_named(self):
        text = log(
            "selected shared VP9+Opus backend mode=3 size=3840x2160 bits=10 transfer=18",
            "load generation=4 codec=VP9 size=3840x2160 bits=10 hdr=1" + LOAD_TAIL,
            "load-completed generation=4",
            "HDR metadata unavailable generation=4; using elementary-stream detection",
            "first-frame generation=4 native_ns=5 presentation_us=5",
        )
        (session,) = report.parse_sessions(text)
        self.assertEqual(session.hdr_label, "HLG")
        self.assertEqual(session.hdr_metadata, "auto")
        self.assertTrue(report.meets_4k_hdr(session))

    def test_sdr_full_hd_does_not_meet_the_requirement(self):
        (session,) = report.parse_sessions(FULL_HD_SDR)
        self.assertFalse(session.hdr)
        self.assertEqual(session.hdr_label, "SDR")
        self.assertFalse(report.meets_4k_hdr(session))

    def test_4k_without_hdr_does_not_meet_the_requirement(self):
        text = log(
            "selected shared AV1+Opus backend mode=3 size=3840x2160 bits=8 transfer=1",
            "load generation=2 codec=AV1 size=3840x2160 bits=8 hdr=0" + LOAD_TAIL,
            "load-completed generation=2",
            "first-frame generation=2 native_ns=5 presentation_us=5",
        )
        (session,) = report.parse_sessions(text)
        self.assertFalse(report.meets_4k_hdr(session))

    def test_hdr_below_4k_does_not_meet_the_requirement(self):
        text = log(
            "selected shared VP9+Opus backend mode=3 size=2560x1440 bits=10 transfer=16",
            "load generation=2 codec=VP9 size=2560x1440 bits=10 hdr=1" + LOAD_TAIL,
            "load-completed generation=2",
            "HDR metadata generation=2 accepted=1",
            "first-frame generation=2 native_ns=5 presentation_us=5",
        )
        (session,) = report.parse_sessions(text)
        self.assertFalse(report.meets_4k_hdr(session))

    def test_rejected_hdr_metadata_does_not_meet_the_requirement(self):
        text = UHD_HDR10.replace("accepted=1", "accepted=0")
        (session,) = report.parse_sessions(text)
        self.assertEqual(session.hdr_metadata, "rejected")
        self.assertFalse(report.meets_4k_hdr(session))

    def test_a_session_that_never_showed_a_frame_does_not_meet_the_requirement(self):
        text = "".join(
            line for line in UHD_HDR10.splitlines(True) if "first-frame" not in line
        )
        (session,) = report.parse_sessions(text)
        self.assertTrue(session.loaded)
        self.assertFalse(session.first_frame)
        self.assertFalse(report.meets_4k_hdr(session))

    def test_resolution_change_raises_the_reached_size(self):
        text = log(
            "selected shared VP9+Opus backend mode=3 size=1920x1080 bits=10 transfer=16",
            "load generation=3 codec=VP9 size=1920x1080 bits=10 hdr=1" + LOAD_TAIL,
            "load-completed generation=3",
            "HDR metadata generation=3 accepted=1",
            "first-frame generation=3 native_ns=5 presentation_us=5",
            "resolution-change generation=3 old=1920x1080 new=3840x2160 pts_us=900",
        )
        (session,) = report.parse_sessions(text)
        self.assertEqual((session.width, session.height), (1920, 1080))
        self.assertEqual((session.max_width, session.max_height), (3840, 2160))
        self.assertTrue(report.meets_4k_hdr(session))

    def test_errors_attach_to_the_session_in_progress(self):
        text = UHD_HDR10 + log("error: Starfish Load() failed")
        (session,) = report.parse_sessions(text)
        self.assertEqual(session.errors, ["Starfish Load() failed"])
        self.assertFalse(report.meets_4k_hdr(session))

    def test_each_load_is_its_own_session_and_inherits_the_selected_stream(self):
        text = UHD_HDR10 + log(
            "load generation=2 codec=AV1 size=3840x2160 bits=10 hdr=1" + LOAD_TAIL,
            "load-completed generation=2",
        )
        first, second = report.parse_sessions(text)
        self.assertEqual((first.generation, second.generation), (1, 2))
        self.assertEqual(second.transfer, 16)
        self.assertEqual(second.audio, "Opus")
        self.assertFalse(second.first_frame)

    def test_other_log_lines_and_garbage_are_ignored(self):
        text = (
            "random engine output\n"
            "[YTAF rate monotonic_us=5] load generation=9 codec=AV1 size=3840x2160 bits=10 hdr=1\n"
            + FULL_HD_SDR
            + "\x00\x01 binary junk load generation=\n"
            + PREFIX.format(7) + "load generation=notanumber codec=AV1\n"
        )
        sessions = report.parse_sessions(text)
        self.assertEqual([session.generation for session in sessions], [1])

    def test_legacy_backend_selections_are_counted(self):
        text = FULL_HD_SDR + log(
            "existing backend (unsupported config)",
            "existing backend (codec/DRM/output mode) audio=1 video=2",
        )
        self.assertEqual(report.count_legacy_selections(text), 2)


class CommandLine(unittest.TestCase):
    def test_reports_4k_hdr_and_succeeds_when_required(self):
        code, output = run_main(UHD_HDR10, "--require-4k-hdr")
        self.assertEqual(code, 0)
        self.assertIn("3840x2160", output)
        self.assertIn("HDR10 (PQ)", output)
        self.assertIn("4K HDR: YES", output)

    def test_fails_when_4k_hdr_is_required_but_only_sdr_played(self):
        code, output = run_main(FULL_HD_SDR, "--require-4k-hdr")
        self.assertEqual(code, 1)
        self.assertIn("1920x1080", output)
        self.assertIn("4K HDR: NO", output)

    def test_without_the_requirement_an_sdr_log_is_not_a_failure(self):
        code, output = run_main(FULL_HD_SDR)
        self.assertEqual(code, 0)
        self.assertIn("4K HDR: NO", output)

    def test_an_empty_log_is_reported_as_no_evidence(self):
        code, output = run_main("")
        self.assertEqual(code, 2)
        self.assertIn("No playback", output)

    def test_one_good_session_among_others_is_enough(self):
        code, output = run_main(FULL_HD_SDR + UHD_HDR10.replace("generation=1", "generation=2"), "--require-4k-hdr")
        self.assertEqual(code, 0)


if __name__ == "__main__":
    unittest.main()
