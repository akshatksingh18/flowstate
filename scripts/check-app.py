#!/usr/bin/env python3
"""Check a built FlowState.app (or the .ipa holding it) before it is offered for sideloading.

Usage: check-app.py [--widgets] <FlowState.app | FlowState.ipa>

Fails unless the bundle has the expected identity and Health usage strings, carries exactly
the HealthKit entitlements in its ad-hoc signature (so the signer enables them), and ships no
provisioning profile, extensions or Watch app. With --widgets it expects the widgets build instead:
the App Group beside HealthKit, Live Activities, and exactly one extension, the widget, with its
own identity and group. Runs on macOS: it uses `codesign`.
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
GROUP = "group.com.akshat.personal.flowstate"
WIDGET = "FlowStateWidget.appex"
WIDGET_ID = BUNDLE_ID + ".widget"
WIDGET_ENTITLEMENTS = {"com.apple.security.application-groups": [GROUP]}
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


def entitlements_of(bundle: Path) -> dict:
    signed = subprocess.run(
        ["codesign", "--display", "--entitlements", "-", "--xml", str(bundle)],
        capture_output=True,
        check=False,
    )
    if signed.returncode != 0 or not signed.stdout.strip():
        fail(f"{bundle.name} has no signature with entitlements: " + signed.stderr.decode(errors="replace"))
    return plistlib.loads(signed.stdout)


def check_widget(app: Path) -> None:
    plugins = app / "PlugIns"
    found = sorted(p.name for p in plugins.iterdir()) if plugins.is_dir() else []
    if found != [WIDGET]:
        fail(f"expected exactly {WIDGET} in PlugIns, found {found}")
    widget = plugins / WIDGET
    info = plistlib.loads((widget / "Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != WIDGET_ID:
        fail(f"widget bundle ID is {info.get('CFBundleIdentifier')!r}, expected {WIDGET_ID}")
    point = info.get("NSExtension", {}).get("NSExtensionPointIdentifier")
    if point != "com.apple.widgetkit-extension":
        fail(f"widget extension point is {point!r}")
    if (widget / "embedded.mobileprovision").exists():
        fail("the widget contains embedded.mobileprovision")
    entitlements = entitlements_of(widget)
    if entitlements != WIDGET_ENTITLEMENTS:
        fail(f"widget entitlements are {entitlements}, expected exactly {WIDGET_ENTITLEMENTS}")


def check(app: Path, widgets: bool) -> None:
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != BUNDLE_ID:
        fail(f"bundle ID is {info.get('CFBundleIdentifier')!r}, expected {BUNDLE_ID}")
    for key in USAGE_KEYS:
        if not str(info.get(key, "")).strip():
            fail(f"Info.plist lacks {key}")
    for name in FORBIDDEN:
        if widgets and name == "PlugIns":
            continue
        if (app / name).exists():
            fail(f"bundle contains {name}")

    expected = dict(EXPECTED_ENTITLEMENTS)
    if widgets:
        expected["com.apple.security.application-groups"] = [GROUP]
        if info.get("NSSupportsLiveActivities") is not True:
            fail("Info.plist lacks NSSupportsLiveActivities")
        check_widget(app)
    elif "NSSupportsLiveActivities" in info:
        fail("the plain app declares Live Activities")
    entitlements = entitlements_of(app)
    if entitlements != expected:
        fail(f"entitlements are {entitlements}, expected exactly {expected}")

    print(
        f"check-app: OK {BUNDLE_ID} {info.get('CFBundleShortVersionString')} "
        f"({info.get('CFBundleVersion')}), entitlements: {', '.join(sorted(entitlements))}"
        + (f", extension: {WIDGET}" if widgets else "")
    )


def main() -> None:
    args = sys.argv[1:]
    widgets = args[:1] == ["--widgets"]
    if widgets:
        args = args[1:]
    if len(args) != 1:
        fail(__doc__.strip().splitlines()[2])
    with tempfile.TemporaryDirectory() as scratch:
        check(find_app(Path(args[0]), Path(scratch)), widgets)


if __name__ == "__main__":
    main()
