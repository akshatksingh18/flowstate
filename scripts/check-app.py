#!/usr/bin/env python3
"""Check a built FlowState.app (or the .ipa holding it) before it is offered for sideloading.

Usage: check-app.py <FlowState.app | FlowState.ipa>

Fails unless the bundle has the expected identity and Health usage strings, carries exactly
the HealthKit entitlements in its ad-hoc signature (so the signer enables them), and ships no
provisioning profile, extensions or Watch app. Runs on macOS: it uses `codesign`.
"""
import plistlib
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

BUNDLE_ID = "com.akshat.personal.flowstate"
EXPECTED_ENTITLEMENTS = {
    "com.apple.developer.healthkit": True,
    "com.apple.developer.healthkit.access": [],
    "com.apple.developer.healthkit.background-delivery": True,
}
USAGE_KEYS = ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSCameraUsageDescription",
              "NSFaceIDUsageDescription")
FORBIDDEN = ("embedded.mobileprovision", "PlugIns", "Watch", "AppClips", "Extensions")


def fail(message: str) -> None:
    print(f"check-app: FAIL: {message}")
    sys.exit(1)


def find_app(path: Path, scratch: Path) -> Path:
    if path.suffix == ".app":
        return path
    if path.suffix != ".ipa":
        fail(f"expected a .app or .ipa, got {path.name}")
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if not all(name.startswith("Payload/") for name in names):
            fail("the IPA holds files outside Payload/")
        archive.extractall(scratch)
    apps = list((scratch / "Payload").glob("*.app"))
    if len(apps) != 1:
        fail(f"expected one app in Payload/, found {len(apps)}")
    return apps[0]


def check(app: Path) -> None:
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != BUNDLE_ID:
        fail(f"bundle ID is {info.get('CFBundleIdentifier')!r}, expected {BUNDLE_ID}")
    for key in USAGE_KEYS:
        if not str(info.get(key, "")).strip():
            fail(f"Info.plist lacks {key}")
    for name in FORBIDDEN:
        if (app / name).exists():
            fail(f"bundle contains {name}")

    signed = subprocess.run(
        ["codesign", "--display", "--entitlements", "-", "--xml", str(app)],
        capture_output=True,
        check=False,
    )
    if signed.returncode != 0 or not signed.stdout.strip():
        fail("the app has no signature with entitlements: " + signed.stderr.decode(errors="replace"))
    entitlements = plistlib.loads(signed.stdout)
    if entitlements != EXPECTED_ENTITLEMENTS:
        fail(f"entitlements are {entitlements}, expected exactly {EXPECTED_ENTITLEMENTS}")

    print(
        f"check-app: OK {BUNDLE_ID} {info.get('CFBundleShortVersionString')} "
        f"({info.get('CFBundleVersion')}), entitlements: {', '.join(sorted(entitlements))}"
    )


def main() -> None:
    if len(sys.argv) != 2:
        fail(__doc__.strip().splitlines()[2])
    with tempfile.TemporaryDirectory() as scratch:
        check(find_app(Path(sys.argv[1]), Path(scratch)))


if __name__ == "__main__":
    main()
