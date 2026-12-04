#!/usr/bin/env python3
"""Acceptance check for the packaged app.

Usage: lt/verify-ipk.py <package.ipk> [--identity lt/identity.json] [--assets lt/assets]

Reads the IPK without unpacking it to disk and without running anything from
it, and fails with a list of problems if the package is not the app this
project means to ship:

- it carries our identity and nothing else, so it installs next to the
  official YouTube app instead of replacing it or taking over phone casting;
- it contains the engine, its private libraries and the ad-filter scripts;
- the engine was built with the Developer Mode storage fix, and the writable
  storage directory is packaged for it;
- the engine asks webOS only for libraries the stock v2.0.2 build also needs.
"""

import argparse
import hashlib
import io
import json
import struct
import sys
import tarfile
from pathlib import Path

# Libraries the upstream v2.0.2 engine links against. That is the build other
# people run on their TVs, so anything beyond this list is a new risk there.
KNOWN_SYSTEM_LIBRARIES = {
    "libasound.so.2",
    "libEGL.so.1",
    "libGLESv2.so.2",
    "libdl.so.2",
    "libpthread.so.0",
    "librt.so.1",
    "libm.so.6",
    "libc.so.6",
    "ld-linux.so.3",
    "libplayerAPIs.so.1",
    "libluna-service2.so.3",
    "libglib-2.0.so.0",
}
BUNDLED_LIBRARIES = {
    "libstdc++.so.6",
    "libgcc_s.so.1",
    "libatomic.so.1",
}
OFFICIAL_APP_ID = "youtube.leanback.v4"
APP_USER_GROUP = 5000
ELF_MACHINE_ARM = 40

# Manifest keys that make webOS send phone casting, voice search or in-app
# search to an app. They are listed here as well as in lt/identity.json, so
# that editing that file cannot switch the check off.
ROUTING_KEYS = (
    "dialAppName",
    "supportQueryRouting",
    "inAppSearchParams",
    "inAppVoiceIntent",
)
# Every key the manifest has today. A key that a later upstream version adds
# fails here by name until someone has looked at what it does.
KNOWN_APPINFO_KEYS = {
    "id",
    "version",
    "vendor",
    "type",
    "main",
    "title",
    "icon",
    "largeIcon",
    "iconColor",
    "spinnerOnLaunch",
    "transparent",
    "handlesRelaunch",
    "supportGIP",
    "nativeLifeCycleInterfaceVersion",
    "requiredMemory",
}
# Fields the webOS packager writes. Anything else (Replaces, Conflicts,
# Depends, ...) could make the installer touch another package.
KNOWN_CONTROL_FIELDS = {
    "Package",
    "Version",
    "Section",
    "Priority",
    "Architecture",
    "Installed-Size",
    "Maintainer",
    "Description",
    "webOS-Package-Format-Version",
    "webOS-Packager-Version",
}
PARENT_DIRECTORIES = {"usr", "usr/palm", "usr/palm/applications", "usr/palm/packages"}


def read_ar(data):
    """Return {member name: bytes} for a Unix ar archive."""
    if data[:8] != b"!<arch>\n":
        raise ValueError("not an ar archive (an IPK must be one)")
    members = {}
    offset = 8
    while offset + 60 <= len(data):
        header = data[offset : offset + 60]
        name = header[:16].decode("ascii").strip().rstrip("/")
        size = int(header[48:58].decode("ascii").strip())
        offset += 60
        if name in members:
            raise ValueError(f"IPK member appears twice: {name}")
        members[name] = data[offset : offset + size]
        offset += size + (size & 1)
    return members


def elf_needed(binary):
    """Return (machine, class bits, [DT_NEEDED names]) of an ELF32 little-endian file."""
    if binary[:4] != b"\x7fELF":
        raise ValueError("not an ELF file")
    bits = {1: 32, 2: 64}.get(binary[4], 0)
    if bits != 32 or binary[5] != 1:
        return struct.unpack_from("<H", binary, 18)[0], bits, []
    machine = struct.unpack_from("<H", binary, 18)[0]
    phoff, = struct.unpack_from("<I", binary, 28)
    phentsize, phnum = struct.unpack_from("<HH", binary, 42)
    loads, dynamic = [], None
    for index in range(phnum):
        p_type, p_offset, p_vaddr, _p_paddr, p_filesz = struct.unpack_from(
            "<IIIII", binary, phoff + index * phentsize
        )
        if p_type == 1:
            loads.append((p_vaddr, p_offset, p_filesz))
        elif p_type == 2:
            dynamic = (p_offset, p_filesz)
    if dynamic is None:
        return machine, bits, []

    def to_offset(vaddr):
        for start, file_offset, size in loads:
            if start <= vaddr < start + size:
                return file_offset + (vaddr - start)
        raise ValueError("address outside loaded segments")

    entries = []
    position = dynamic[0]
    while position < dynamic[0] + dynamic[1]:
        tag, value = struct.unpack_from("<iI", binary, position)
        position += 8
        if tag == 0:
            break
        entries.append((tag, value))
    strtab = to_offset(next(value for tag, value in entries if tag == 5))

    def string_at(index):
        end = binary.index(b"\0", strtab + index)
        return binary[strtab + index : end].decode("utf-8", "replace")

    return machine, bits, [string_at(value) for tag, value in entries if tag == 1]


def member_path(raw_name):
    """A tar member's path without the leading "./" and trailing "/"."""
    name = raw_name[2:] if raw_name.startswith("./") else raw_name
    return name.rstrip("/")


def load_object(raw, label, problems):
    """Parse a JSON object, reporting keys that occur more than once."""
    repeated = []

    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                repeated.append(key)
            result[key] = value
        return result

    data = json.loads(raw, object_pairs_hook=pairs)
    if repeated:
        problems.append(f"{label} repeats keys: {sorted(set(repeated))}")
    return data if isinstance(data, dict) else {}


def verify(ipk_path, identity, assets_dir):
    """Return the list of problems; empty means the package is acceptable."""
    try:
        return _verify(Path(ipk_path).read_bytes(), identity, assets_dir)
    except (ValueError, KeyError, StopIteration, struct.error, tarfile.TarError) as error:
        # A package that cannot be read is a failed check, not a crash.
        return [f"package could not be read: {error}"]


def _verify(ipk_bytes, identity, assets_dir):
    problems = []

    def check(condition, message):
        if not condition:
            problems.append(message)

    app_id = identity["id"]
    members = read_ar(ipk_bytes)
    for required in ("debian-binary", "control.tar.gz", "data.tar.gz"):
        check(required in members, f"IPK member missing: {required}")
    if problems:
        return problems

    with tarfile.open(fileobj=io.BytesIO(members["control.tar.gz"])) as control_tar:
        control_names = sorted(
            member_path(m.name) for m in control_tar.getmembers() if member_path(m.name)
        )
        control_member = next(
            (m for m in control_tar.getmembers() if member_path(m.name) == "control"), None
        )
        control_text = (
            control_tar.extractfile(control_member).read().decode() if control_member else ""
        )
    extra_control = [name for name in control_names if name != "control"]
    check(not extra_control,
          f"control archive carries more than the control file: {extra_control} "
          "(install scripts are not expected)")
    control = dict(
        line.split(": ", 1) for line in control_text.splitlines() if ": " in line
    )
    check(control.get("Package") == app_id,
          f"control Package is {control.get('Package')!r}, expected {app_id!r}")
    check(control.get("Version") == identity["version"],
          f"control Version is {control.get('Version')!r}, expected {identity['version']!r}")
    check(control.get("Architecture") == "arm",
          f"control Architecture is {control.get('Architecture')!r}, expected 'arm'")
    unexpected_fields = sorted(set(control) - KNOWN_CONTROL_FIELDS)
    check(not unexpected_fields,
          f"control file has unexpected fields: {unexpected_fields}")

    app_root = f"usr/palm/applications/{app_id}/"
    package_root = f"usr/palm/packages/{app_id}/"
    files, directories = {}, {}
    unsafe, outside, special = [], [], []
    with tarfile.open(fileobj=io.BytesIO(members["data.tar.gz"])) as data_tar:
        for member in data_tar.getmembers():
            name = member_path(member.name)
            if name in ("", "."):
                continue
            if member.name.startswith("/") or ".." in name.split("/"):
                unsafe.append(member.name)
                continue
            inside = any(
                name == root.rstrip("/") or name.startswith(root)
                for root in (app_root, package_root)
            )
            if not inside and not (member.isdir() and name in PARENT_DIRECTORIES):
                outside.append(name)
            if member.isdir():
                directories[name] = member
            elif member.isfile():
                files[name] = (member, data_tar.extractfile(member).read())
            else:
                special.append(name)
    check(not unsafe, f"unsafe paths in the package: {unsafe[:3]}")
    check(not outside,
          f"package installs files outside its own two folders: {sorted(outside)[:3]}")
    check(not special,
          f"package contains links or special files: {sorted(special)[:3]}")
    check(not any(OFFICIAL_APP_ID in name for name in list(files) + list(directories)),
          "package touches the official YouTube app id")

    def app_file(relative):
        entry = files.get(app_root + relative)
        return entry[1] if entry else None

    def check_present(relative, label):
        content = app_file(relative)
        check(content is not None, f"{label} missing")
        check(content is None or len(content) > 0, f"{label} is empty")
        return content

    packageinfo_entry = files.get(package_root + "packageinfo.json")
    check(packageinfo_entry is not None, "packageinfo.json missing")
    if packageinfo_entry is not None:
        packageinfo = load_object(packageinfo_entry[1], "packageinfo.json", problems)
        check(packageinfo.get("id") == app_id and packageinfo.get("app") == app_id,
              f"packageinfo.json names another app: id {packageinfo.get('id')!r}, "
              f"app {packageinfo.get('app')!r}")

    appinfo_raw = app_file("appinfo.json")
    check(appinfo_raw is not None, "appinfo.json missing")
    appinfo = load_object(appinfo_raw, "appinfo.json", problems) if appinfo_raw else {}
    for key in ("id", "title", "vendor", "version", "iconColor"):
        check(appinfo.get(key) == identity[key],
              f"appinfo {key} is {appinfo.get(key)!r}, expected {identity[key]!r}")
    forbidden = list(ROUTING_KEYS)
    forbidden += [key for key in identity.get("remove", []) if key not in forbidden]
    for key in forbidden:
        check(key not in appinfo,
              f"appinfo still has {key!r}; it would compete with the official app")
    unknown_keys = sorted(set(appinfo) - KNOWN_APPINFO_KEYS - set(forbidden))
    check(not unknown_keys,
          f"appinfo has keys this check does not know: {unknown_keys}; "
          "find out what they do, then add them to KNOWN_APPINFO_KEYS")
    check(appinfo.get("type") == "native", "appinfo type must be 'native'")
    check(appinfo.get("main") == "cobalt", "appinfo main must be 'cobalt'")

    engine = app_file("cobalt")
    check(engine is not None, "engine binary 'cobalt' missing")
    if engine is not None:
        check(files[app_root + "cobalt"][0].mode & 0o555 == 0o555,
              "engine binary is not readable and executable for the app user")
        machine, bits, needed = elf_needed(engine)
        check(machine == ELF_MACHINE_ARM and bits == 32,
              f"engine is not 32-bit ARM (machine {machine}, {bits}-bit)")
        unexpected = sorted(set(needed) - KNOWN_SYSTEM_LIBRARIES - BUNDLED_LIBRARIES)
        check(not unexpected,
              f"engine needs libraries the confirmed build does not: {unexpected}")
        for library in sorted(set(needed) & BUNDLED_LIBRARIES):
            check(app_file(f"lib/{library}") is not None,
                  f"engine needs {library} but lib/{library} is not packaged")
        check(b"/web/adblock/adblockPreload.js" in engine,
              "engine lacks the early ad-filter preload hook")
        check(b"/storage\0" in engine,
              "engine lacks the Developer Mode storage fallback (PR #178)")

    check(app_file("lib/libfdk-aac.so") is not None, "lib/libfdk-aac.so missing")
    for name in sorted(files):
        if not name.startswith(app_root + "lib/"):
            continue
        short = name[len(app_root):]
        if ".so" not in short.rsplit("/", 1)[-1]:
            continue  # build notes and the like; only libraries are checked
        try:
            machine, bits, _needed = elf_needed(files[name][1])
        except ValueError:
            problems.append(f"{short} is not a library")
            continue
        check(machine == ELF_MACHINE_ARM and bits == 32, f"{short} is not 32-bit ARM")

    storage = directories.get(app_root + "storage")
    check(storage is not None, "writable storage/ directory is not packaged")
    if storage is not None:
        check(storage.gid == APP_USER_GROUP and storage.mode & 0o070 == 0o070,
              f"storage/ must be writable for group {APP_USER_GROUP}, "
              f"is gid {storage.gid} mode {oct(storage.mode)}")

    preload = check_present("content/web/adblock/adblockPreload.js", "adblockPreload.js")
    check_present("content/web/adblock/adblockMain.js", "adblockMain.js")
    check_present("content/web/adblock/adblockMain.css", "adblockMain.css")
    if preload is not None:
        for marker in (b"adPlacements", b"adSlots", b"playerAds", b"__ytafPreloadExecuted"):
            check(marker in preload, f"adblockPreload.js lacks {marker.decode()}")
    check_present("content/system_fonts/fonts.xml", "system font map")
    check(any(name.startswith(app_root + "content/icu/") for name in files), "ICU data missing")
    check(any(name.startswith(app_root + "content/ssl/certs/") for name in files),
          "TLS root certificates missing")

    for icon in ("icon.png", "largeIcon.png"):
        packaged = app_file(icon)
        ours = (Path(assets_dir) / icon).read_bytes()
        check(packaged is not None and
              hashlib.sha256(packaged).digest() == hashlib.sha256(ours).digest(),
              f"{icon} is not our icon")

    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("ipk")
    here = Path(__file__).resolve().parent
    parser.add_argument("--identity", default=str(here / "identity.json"))
    parser.add_argument("--assets", default=str(here / "assets"))
    args = parser.parse_args()

    identity = json.loads(Path(args.identity).read_text(encoding="utf-8"))
    problems = verify(args.ipk, identity, args.assets)
    if problems:
        print(f"FAIL: {args.ipk}")
        for problem in problems:
            print(f"  - {problem}")
        return 1
    print(f"OK: {args.ipk} is {identity['title']} ({identity['id']} {identity['version']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
