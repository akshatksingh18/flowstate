#!/usr/bin/env python3
"""Check the widget-check probe (WidgetCheck.app, or the .ipa holding it) before it is offered for sideloading.

Usage: check-widget-check.py <WidgetCheck.app | FlowState-widget-check.ipa>

Fails unless the app has its own bundle ID (never FlowState's), asks for Live Activities, embeds
exactly one WidgetKit extension whose ID extends the app's, both carry exactly the App Group
entitlement in their ad-hoc signatures (so the signer registers the group), and nothing ships a
provisioning profile. FlowState's own IPA keeps its no-extension check (check-app.py).
Runs on macOS: it uses `codesign` and `lipo`.
"""
import plistlib
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

APP_ID = "com.akshat.personal.widgetcheck"
WIDGET_ID = APP_ID + ".widget"
ENTITLEMENTS = {"com.apple.security.application-groups": ["group.com.akshat.personal.widgetcheck"]}
WIDGET_POINT = "com.apple.widgetkit-extension"


def fail(message: str) -> None:
    print(f"check-widget-check: FAIL: {message}")
    sys.exit(1)


def find_app(path: Path, scratch: Path) -> Path:
    if path.suffix == ".app":
        return path
    if path.suffix != ".ipa":
        fail(f"expected a .app or .ipa, got {path.name}")
    with zipfile.ZipFile(path) as archive:
        if not all(name.startswith("Payload/") for name in archive.namelist()):
            fail("the IPA holds files outside Payload/")
        archive.extractall(scratch)
    apps = list((scratch / "Payload").glob("*.app"))
    if len(apps) != 1:
        fail(f"expected one app in Payload/, found {len(apps)}")
    return apps[0]


def info(bundle: Path) -> dict:
    return plistlib.loads((bundle / "Info.plist").read_bytes())


def entitlements(bundle: Path) -> dict:
    signed = subprocess.run(
        ["codesign", "--display", "--entitlements", "-", "--xml", str(bundle)],
        capture_output=True,
        check=False,
    )
    if signed.returncode != 0 or not signed.stdout.strip():
        fail(f"{bundle.name} has no signature with entitlements: " + signed.stderr.decode(errors="replace"))
    return plistlib.loads(signed.stdout)


def check_bundle(bundle: Path, expected_id: str) -> dict:
    plist = info(bundle)
    if plist.get("CFBundleIdentifier") != expected_id:
        fail(f"{bundle.name} bundle ID is {plist.get('CFBundleIdentifier')!r}, expected {expected_id}")
    if (bundle / "embedded.mobileprovision").exists():
        fail(f"{bundle.name} ships a provisioning profile")
    executable = bundle / plist["CFBundleExecutable"]
    arch = subprocess.run(["lipo", str(executable), "-verify_arch", "arm64"], check=False)
    if arch.returncode != 0:
        fail(f"{bundle.name} is not an arm64 binary")
    found = entitlements(bundle)
    if found != ENTITLEMENTS:
        fail(f"{bundle.name} entitlements are {found}, expected exactly {ENTITLEMENTS}")
    return plist


def check(app: Path) -> None:
    plist = check_bundle(app, APP_ID)
    if plist.get("NSSupportsLiveActivities") is not True:
        fail("Info.plist lacks NSSupportsLiveActivities = YES")
    for name in ("Watch", "AppClips", "Extensions"):
        if (app / name).exists():
            fail(f"bundle contains {name}")

    plugins = sorted((app / "PlugIns").glob("*.appex")) if (app / "PlugIns").is_dir() else []
    if len(plugins) != 1:
        fail(f"expected one extension in PlugIns/, found {len(plugins)}")
    widget = plugins[0]
    widget_plist = check_bundle(widget, WIDGET_ID)
    point = widget_plist.get("NSExtension", {}).get("NSExtensionPointIdentifier")
    if point != WIDGET_POINT:
        fail(f"{widget.name} extension point is {point!r}, expected {WIDGET_POINT}")
    for key in ("CFBundleShortVersionString", "CFBundleVersion"):
        if widget_plist.get(key) != plist.get(key):
            fail(f"{widget.name} {key} {widget_plist.get(key)!r} differs from the app's {plist.get(key)!r}")

    print(
        f"check-widget-check: OK {APP_ID} {plist.get('CFBundleShortVersionString')} "
        f"({plist.get('CFBundleVersion')}) with {widget.name} ({WIDGET_ID}), "
        f"App Group {ENTITLEMENTS['com.apple.security.application-groups'][0]} on both"
    )


def main() -> None:
    if len(sys.argv) != 2:
        fail(__doc__.strip().splitlines()[2])
    with tempfile.TemporaryDirectory() as scratch:
        check(find_app(Path(sys.argv[1]), Path(scratch)))


if __name__ == "__main__":
    main()
