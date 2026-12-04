#!/usr/bin/env python3
"""Tests for lt/verify-ipk.py: the guard that keeps a package from replacing
the official YouTube app or taking over what belongs to it.

    python3 lt/tests/test_verify_ipk.py

The packages are built in memory. They are far from complete (no engine), so
each test looks for one particular complaint and not for a clean result.
"""
from __future__ import annotations

import importlib.util
import io
import json
import tarfile
import tempfile
import unittest
from pathlib import Path

LT_DIR = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("verify_ipk", LT_DIR / "verify-ipk.py")
verify_ipk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verify_ipk)

IDENTITY = json.loads((LT_DIR / "identity.json").read_text(encoding="utf-8"))
APP_ID = IDENTITY["id"]
APP_ROOT = f"usr/palm/applications/{APP_ID}"
PACKAGE_ROOT = f"usr/palm/packages/{APP_ID}"
REAL_PACKAGE = LT_DIR.parent / "output" / f"{APP_ID}_{IDENTITY['version']}_arm.ipk"

GOOD_APPINFO = {
    "id": APP_ID,
    "version": IDENTITY["version"],
    "vendor": IDENTITY["vendor"],
    "type": "native",
    "main": "cobalt",
    "title": IDENTITY["title"],
    "icon": "icon.png",
    "largeIcon": "largeIcon.png",
    "iconColor": IDENTITY["iconColor"],
    "spinnerOnLaunch": False,
    "transparent": True,
    "handlesRelaunch": True,
    "supportGIP": True,
    "nativeLifeCycleInterfaceVersion": 2,
    "requiredMemory": 512,
}
GOOD_CONTROL = (
    f"Package: {APP_ID}\nVersion: {IDENTITY['version']}\nSection: misc\n"
    "Priority: optional\nArchitecture: arm\nInstalled-Size: 1\n"
    "Maintainer: N/A <nobody@example.com>\nDescription: This is a webOS application.\n"
    "webOS-Package-Format-Version: 2\nwebOS-Packager-Version: x.y.x\n"
)


def tar_gz(entries):
    """entries: (name, kind, payload) with kind 'file', 'dir' or 'symlink'."""
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode="w:gz") as archive:
        for name, kind, payload in entries:
            info = tarfile.TarInfo(name)
            if kind == "dir":
                info.type = tarfile.DIRTYPE
                info.mode = 0o775
                archive.addfile(info)
            elif kind == "symlink":
                info.type = tarfile.SYMTYPE
                info.linkname = payload
                archive.addfile(info)
            else:
                data = payload if isinstance(payload, bytes) else payload.encode()
                info.size = len(data)
                info.mode = 0o644
                archive.addfile(info, io.BytesIO(data))
    return buffer.getvalue()


def ar(members):
    blob = b"!<arch>\n"
    for name, data in members:
        header = f"{name:<16}{0:<12}{0:<6}{0:<6}{'100644':<8}{len(data):<10}`\n"
        blob += header.encode("ascii") + data + (b"\n" if len(data) & 1 else b"")
    return blob


def package(appinfo=None, control=GOOD_CONTROL, control_extra=(), data_extra=(),
            packageinfo=None, appinfo_raw=None, data_twice=False):
    appinfo_text = appinfo_raw or json.dumps(GOOD_APPINFO if appinfo is None else appinfo)
    packageinfo = packageinfo or {"id": APP_ID, "version": IDENTITY["version"], "app": APP_ID}
    data = tar_gz(
        [
            ("./usr", "dir", None),
            ("./usr/palm", "dir", None),
            ("./usr/palm/applications", "dir", None),
            (f"./{APP_ROOT}", "dir", None),
            (f"./{APP_ROOT}/appinfo.json", "file", appinfo_text),
            ("./usr/palm/packages", "dir", None),
            (f"./{PACKAGE_ROOT}", "dir", None),
            (f"./{PACKAGE_ROOT}/packageinfo.json", "file", json.dumps(packageinfo)),
        ]
        + list(data_extra)
    )
    members = [
        ("debian-binary", b"2.0\n"),
        ("control.tar.gz", tar_gz([("./control", "file", control)] + list(control_extra))),
        ("data.tar.gz", data),
    ]
    if data_twice:
        members.append(("data.tar.gz", data))
    return ar(members)


def problems_of(blob, identity=IDENTITY):
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "test.ipk"
        path.write_bytes(blob)
        return verify_ipk.verify(str(path), identity, str(LT_DIR / "assets"))


class GuardTests(unittest.TestCase):
    def assertComplains(self, problems, fragment):
        self.assertTrue(
            any(fragment in problem for problem in problems),
            f"expected a complaint containing {fragment!r}, got: {problems}",
        )

    def assertSilentAbout(self, problems, fragment):
        self.assertFalse(
            any(fragment in problem for problem in problems),
            f"unexpected complaint containing {fragment!r}: {problems}",
        )

    def test_plain_package_raises_none_of_the_guard_complaints(self):
        problems = problems_of(package())
        for fragment in ("compete", "does not know", "repeats keys", "outside",
                         "links or special", "unsafe", "control archive",
                         "unexpected fields", "packageinfo", "could not be read",
                         "official YouTube"):
            self.assertSilentAbout(problems, fragment)

    def test_routing_keys_are_refused_whatever_identity_json_says(self):
        lenient = dict(IDENTITY, remove=[])
        for key in ("dialAppName", "supportQueryRouting", "inAppSearchParams",
                    "inAppVoiceIntent"):
            with self.subTest(key=key):
                problems = problems_of(package(dict(GOOD_APPINFO, **{key: "x"})), lenient)
                self.assertComplains(problems, f"appinfo still has {key!r}")

    def test_keys_listed_in_identity_json_are_refused_too(self):
        strict = dict(IDENTITY, remove=["someFutureKey"])
        problems = problems_of(package(dict(GOOD_APPINFO, someFutureKey=1)), strict)
        self.assertComplains(problems, "appinfo still has 'someFutureKey'")

    def test_a_manifest_key_nobody_has_looked_at_fails_by_name(self):
        problems = problems_of(package(dict(GOOD_APPINFO, mimeTypes=[{"scheme": "vnd.youtube"}])))
        self.assertComplains(problems, "does not know: ['mimeTypes']")

    def test_repeated_manifest_keys_are_reported(self):
        raw = json.dumps(GOOD_APPINFO)[:-1] + ', "id": "youtube.leanback.v4"}'
        problems = problems_of(package(appinfo_raw=raw))
        self.assertComplains(problems, "appinfo.json repeats keys: ['id']")

    def test_links_are_refused(self):
        link = (f"./{APP_ROOT}/sneaky", "symlink", "/usr/palm/applications/youtube.leanback.v4")
        self.assertComplains(problems_of(package(data_extra=[link])), "links or special files")

    def test_files_under_another_app_are_refused(self):
        stray = ("./usr/palm/applications/youtube.leanback.v4/appinfo.json", "file", "{}")
        problems = problems_of(package(data_extra=[stray]))
        self.assertComplains(problems, "outside its own two folders")
        self.assertComplains(problems, "official YouTube app id")

    def test_files_outside_usr_palm_are_refused(self):
        stray = ("./usr/bin/tool", "file", "x")
        self.assertComplains(problems_of(package(data_extra=[stray])),
                             "outside its own two folders")

    def test_parent_directory_paths_are_refused(self):
        stray = (f"./{APP_ROOT}/../other/appinfo.json", "file", "{}")
        self.assertComplains(problems_of(package(data_extra=[stray])), "unsafe paths")

    def test_a_second_data_archive_is_refused(self):
        self.assertComplains(problems_of(package(data_twice=True)),
                             "IPK member appears twice: data.tar.gz")

    def test_control_fields_that_touch_other_packages_are_refused(self):
        control = GOOD_CONTROL + "Replaces: youtube.leanback.v4\n"
        self.assertComplains(problems_of(package(control=control)),
                             "unexpected fields: ['Replaces']")

    def test_install_scripts_are_refused(self):
        script = ("./postinst", "file", "#!/bin/sh\n")
        self.assertComplains(problems_of(package(control_extra=[script])),
                             "control archive carries more than the control file")

    def test_package_metadata_naming_another_app_is_refused(self):
        info = {"id": "youtube.leanback.v4", "version": "1.0.0", "app": "youtube.leanback.v4"}
        self.assertComplains(problems_of(package(packageinfo=info)),
                             "packageinfo.json names another app")

    def test_garbage_is_a_failed_check_not_a_crash(self):
        self.assertComplains(problems_of(b"not a package"), "could not be read")

    @unittest.skipUnless(REAL_PACKAGE.exists(), "no built package in output/")
    def test_the_built_package_passes(self):
        self.assertEqual(
            verify_ipk.verify(str(REAL_PACKAGE), IDENTITY, str(LT_DIR / "assets")), []
        )


if __name__ == "__main__":
    unittest.main()
