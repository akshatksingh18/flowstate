#!/usr/bin/env python3
"""Targeted offline tests for installer identity, package and device selection."""

import importlib.util
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import plistlib
import sys
import tempfile
from types import SimpleNamespace
import unittest
import zipfile


spec = importlib.util.spec_from_file_location("installer", Path(__file__).with_name("install-flowstate.py"))
installer = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = installer
spec.loader.exec_module(installer)


class InstallerTests(unittest.TestCase):
    def test_identity_requires_same_team_and_healthkit(self):
        team = "TESTTEAM01"
        bundle = installer.BUNDLE_ID + "." + team
        info = {"CFBundleIdentifier": bundle}
        grants = {"application-identifier": team + "." + bundle,
                  "com.apple.developer.team-identifier": team,
                  "get-task-allow": True, "keychain-access-groups": [team + ".*"]}
        grants.update(dict.fromkeys(installer.HEALTH, True))
        profile = {"Entitlements": grants}
        self.assertTrue(installer.valid_identity(info, profile, grants))
        for key in ("application-identifier", "com.apple.developer.team-identifier", *installer.HEALTH,
                    "keychain-access-groups"):
            changed = dict(grants)
            del changed[key]
            self.assertFalse(installer.valid_identity(info, profile, changed))
        self.assertFalse(installer.valid_identity({"CFBundleIdentifier": installer.BUNDLE_ID}, profile, grants))

    def test_profiled_device_only_and_usb_preferred(self):
        devices = [{"DeviceID": index, "Properties": {"SerialNumber": serial, "ConnectionType": connection}}
                   for index, serial, connection in [(1, "other", "USB"), (2, "test", "Network"), (3, "test", "USB")]]
        self.assertEqual(installer.select_device(devices, "TEST"), 3)
        self.assertEqual(installer.select_device(devices[:2], "test"), 2)
        with self.assertRaises(installer.InstallError):
            installer.select_device(devices, "missing")

    def test_plain_ipa_checksum_and_identity(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "FlowState-1.0.0-1-abc.ipa"
            info = {"CFBundleIdentifier": installer.BUNDLE_ID, "CFBundleVersion": "1"}
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("Payload/FlowState.app/Info.plist", plistlib.dumps(info))
            checksum = installer.digest(path)
            self.assertEqual(installer.verify_source(path, checksum), (info, checksum))
            with self.assertRaises(installer.InstallError):
                installer.verify_source(path, "0" * 64)
            with zipfile.ZipFile(path, "a") as archive:
                archive.writestr("Payload/FlowState.app/PlugIns/Widget.appex/Info.plist", b"")
            with self.assertRaises(installer.InstallError):
                installer.verify_source(path, installer.digest(path))

    def test_refresh_cache_updates_registered_build_without_changing_account_or_schedule(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory)
            target = cache / "refresh_store" / "FlowState.app"
            target.mkdir(parents=True)
            bundle = installer.BUNDLE_ID + ".TESTTEAM01"
            profile = SimpleNamespace(bundle_id=bundle, device="test-device")
            old = {"CFBundleIdentifier": bundle, "CFBundleVersion": "81"}
            new = {**old, "CFBundleVersion": "92"}
            (target / "Info.plist").write_bytes(plistlib.dumps(old))
            schedule = (datetime.now(timezone.utc) + timedelta(days=1)).isoformat()
            entry = {"path": str(target), "bundle_id": bundle, "scheduled_refresh": schedule}
            store = {"accounts": {"test-account": {"team_id": "TESTTEAM01"}}, "refreshes": {"test-device": {
                "account": "test-account", "udid": profile.device, "apps": [entry]}}}
            settings = cache / "accounts.json"
            settings.write_text(json.dumps(store))
            original_settings = settings.read_bytes()
            signed = cache / "signed.ipa"
            with zipfile.ZipFile(signed, "w") as archive:
                archive.writestr("Payload/FlowState.app/Info.plist", plistlib.dumps(new))
            self.assertTrue(installer.sync_refresh_cache(cache, profile, signed, new))
            self.assertEqual(settings.read_bytes(), original_settings)
            self.assertEqual(installer.refresh_registration(cache, profile)[1], 92)
            previous = list(target.parent.glob("FlowState.app.previous-*"))
            self.assertEqual(len(previous), 1)
            self.assertEqual(plistlib.loads((previous[0] / "Info.plist").read_bytes()), old)
            with self.assertRaises(installer.InstallError):
                installer.sync_refresh_cache(cache, profile, signed, old)
            entry["scheduled_refresh"] = datetime.now(timezone.utc).isoformat()
            settings.write_text(json.dumps(store))
            with self.assertRaises(installer.InstallError):
                installer.sync_refresh_cache(cache, profile, signed, {**new, "CFBundleVersion": "93"})
            self.assertEqual(installer.refresh_registration(cache, profile)[1], 92)
            store["accounts"]["test-account"]["team_id"] = "OTHERTEAM"
            settings.write_text(json.dumps(store))
            with self.assertRaises(installer.InstallError):
                installer.refresh_registration(cache, profile)


if __name__ == "__main__":
    unittest.main()
