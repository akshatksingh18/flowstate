#!/usr/bin/env python3
"""Targeted offline tests for installer identity, package and device selection."""

import importlib.util
from pathlib import Path
import plistlib
import sys
import tempfile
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


if __name__ == "__main__":
    unittest.main()
