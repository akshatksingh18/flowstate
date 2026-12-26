#!/usr/bin/env python3
"""Install the plain FlowState IPA with Impactor's existing local signing material.

No Apple login, certificate creation, revocation, or profile renewal is performed.
"""

import argparse
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import plistlib
import re
import shutil
import socket
import stat
import struct
import subprocess
import tempfile
import uuid
import zipfile


BUNDLE_ID = "com.akshat.personal.flowstate"
HEALTH = ("com.apple.developer.healthkit", "com.apple.developer.healthkit.background-delivery")
CLI_NAME = "plumesign-windows-arm64.exe"
CLI_SHA256 = "cb137127c3c4f1f5b43340bdf3976b5f5d581017152d7c218953e0575f2ec0c0"
DOWNLOADS = Path.home() / "Downloads" / "IPAs"
ROOT = Path(__file__).resolve().parents[1]


class InstallError(Exception):
    pass


def require(condition, message):
    if not condition:
        raise InstallError(message)


def run(command, data=None):
    result = subprocess.run(command, input=data, capture_output=True, timeout=180,
                            env={**os.environ, "RUST_LOG": "warn"})
    require(result.returncode == 0, f"{Path(command[0]).name} failed (exit {result.returncode}).")
    return result.stdout


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def signature_slots(binary):
    require(binary[:4] == b"\xcf\xfa\xed\xfe", "Expected a thin 64-bit Mach-O executable.")
    offset = 32
    for _ in range(struct.unpack_from("<I", binary, 16)[0]):
        cmd, size = struct.unpack_from("<II", binary, offset)
        require(size >= 8, "Invalid Mach-O load command.")
        if cmd == 0x1D:  # LC_CODE_SIGNATURE
            start, length = struct.unpack_from("<II", binary, offset + 8)
            signature = binary[start:start + length]
            magic, total, count = struct.unpack_from(">III", signature)
            require(magic == 0xFADE0CC0 and total <= len(signature), "Invalid code signature.")
            slots = {}
            for index in range(count):
                slot, position = struct.unpack_from(">II", signature, 12 + index * 8)
                _, length = struct.unpack_from(">II", signature, position)
                require(length >= 8 and position + length <= total, "Invalid signature slot.")
                slots[slot] = signature[position:position + length]
            return slots
        offset += size
    raise InstallError("Executable has no code signature.")


def entitlements(slots):
    return plistlib.loads(slots[5][8:])


@dataclass
class SigningProfile:
    path: Path
    key: Path
    certificate: bytes
    expiry: datetime
    bundle_id: str
    device: str
    build: int
    entitlements: dict


def valid_identity(info, profile, signed):
    grants = profile["Entitlements"]
    team = grants["com.apple.developer.team-identifier"]
    bundle_id = info["CFBundleIdentifier"]
    identity = {"application-identifier": team + "." + bundle_id,
                "com.apple.developer.team-identifier": team, "get-task-allow": True,
                **dict.fromkeys(HEALTH, True)}
    return (bundle_id == BUNDLE_ID + "." + team and
            all(grants.get(k) == v and signed.get(k) == v for k, v in identity.items()) and
            bool(signed.get("keychain-access-groups")))


def cached_profile(cache, openssl, now):
    keys = []
    for key in (cache / "keys").rglob("key.pem"):
        try:
            keys.append((key, run([openssl, "pkey", "-in", str(key), "-pubout"])))
        except InstallError:
            continue
    matches = []
    for path in (cache / "refresh_store").rglob("embedded.mobileprovision"):
        try:
            info = plistlib.loads((path.parent / "Info.plist").read_bytes())
            if not info.get("CFBundleIdentifier", "").startswith(BUNDLE_ID + "."):
                continue
            profile = plistlib.loads(run([openssl, "cms", "-verify", "-noverify", "-inform", "DER", "-in", str(path)]))
            expiry = profile["ExpirationDate"].replace(tzinfo=timezone.utc)
            devices = profile["ProvisionedDevices"]
            binary = (path.parent / info["CFBundleExecutable"]).read_bytes()
            signed = entitlements(signature_slots(binary))
            if expiry <= now or len(devices) != 1 or not valid_identity(info, profile, signed):
                continue
            for cert in profile["DeveloperCertificates"]:
                try:
                    public_key = run([openssl, "x509", "-inform", "DER", "-pubkey", "-noout"], cert)
                    run([openssl, "x509", "-inform", "DER", "-checkend", "0", "-noout"], cert)
                except InstallError:
                    continue
                for key, public in keys:
                    if public_key == public:
                        matches.append(SigningProfile(path, key, cert, expiry, info["CFBundleIdentifier"],
                                                       devices[0], int(info["CFBundleVersion"]), signed))
        except (InstallError, ValueError, KeyError, struct.error, OSError, plistlib.InvalidFileException):
            continue
    require(matches, "No usable FlowState profile and certificate. Sign in to Impactor and renew the profile.")
    identities = {(match.bundle_id, match.device) for match in matches}
    require(len(identities) == 1, "Multiple FlowState identities found. Choose the correct account in Impactor.")
    return max(matches, key=lambda item: (item.expiry, item.build))


def package_info(archive, signed=False):
    names = archive.namelist()
    infos = [name for name in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", name)]
    require(len(infos) == 1, "Expected one FlowState application in the IPA.")
    prefix = infos[0].removesuffix("Info.plist")
    require(not any(name.startswith(prefix + folder + "/") for name in names
                    for folder in ("PlugIns", "Watch", "AppClips", "Extensions")),
            "This script can't sign extensions such as the widgets. Use IPA Installer.")
    require(signed or prefix + "embedded.mobileprovision" not in names, "Expected a plain, CI-built IPA.")
    return prefix, plistlib.loads(archive.read(infos[0]))


def staged_ipa(explicit):
    if explicit:
        return explicit
    candidates = []
    for path in DOWNLOADS.glob("FlowState-*.ipa"):
        match = re.fullmatch(r"FlowState-\d+\.\d+\.\d+-(\d+)-[0-9a-f]+\.ipa", path.name)
        if match:
            candidates.append((int(match[1]), path))
    require(candidates, "No staged plain FlowState IPA found; provide its path with --ipa.")
    return max(candidates)[1]


def verify_source(path, expected_hash):
    if not expected_hash:
        checksums = [path.parent / "SHA256SUMS"]
        for parent in ROOT.parents:
            if parent.name == "personal-project":
                checksums.extend((parent / "final-ipas" / "flowstate" / "testing").glob("*/SHA256SUMS"))
                break
        for checksum in checksums:
            if checksum.is_file():
                for line in checksum.read_text().splitlines():
                    fields = line.split(maxsplit=1)
                    if len(fields) == 2 and fields[1].lstrip("*") == path.name:
                        expected_hash = fields[0]
    require(expected_hash and digest(path) == expected_hash.lower(),
            "IPA checksum missing or differs from CI's SHA256SUMS. Supply the verified --sha256 if needed.")
    with zipfile.ZipFile(path) as archive:
        _, info = package_info(archive)
        require(info.get("CFBundleIdentifier") == BUNDLE_ID, "Wrong source bundle identity.")
        return info, expected_hash.lower()


def verify_signed(path, source, profile, openssl, scratch):
    with zipfile.ZipFile(path) as archive:
        require(archive.testzip() is None, "Signed IPA has damaged files.")
        prefix, info = package_info(archive, signed=True)
        require(info["CFBundleIdentifier"] == profile.bundle_id, "Signed bundle identity changed.")
        require(all(info[key] == source[key] for key in ("CFBundleVersion", "CFBundleShortVersionString")),
                "Signed version or build changed.")
        require(archive.read(prefix + "embedded.mobileprovision") == profile.path.read_bytes(),
                "Signed profile changed.")
        slots = signature_slots(archive.read(prefix + info["CFBundleExecutable"]))
        signed = entitlements(slots)
        require(signed == profile.entitlements, "Signed entitlements differ from the cached app.")
        directory = scratch / "codedirectory"
        directory.write_bytes(slots[0])
        signer = scratch / "signer.pem"
        run([openssl, "cms", "-verify", "-binary", "-noverify", "-inform", "DER", "-content", str(directory),
             "-signer", str(signer)], slots[0x10000][8:])
        require(run([openssl, "x509", "-in", str(signer), "-outform", "DER"]) == profile.certificate,
                "Signature certificate differs from the selected profile.")


def refresh_registration(cache, profile):
    store_path = cache / "accounts.json"
    if not store_path.is_file():
        return None
    store = json.loads(store_path.read_text(encoding="utf-8-sig"))
    matches = [(app, store.get("accounts", {}).get(device.get("account")))
               for device in store.get("refreshes", {}).values()
               if device.get("udid", "").lower() == profile.device.lower()
               for app in device.get("apps", []) if app.get("bundle_id") == profile.bundle_id]
    require(len(matches) <= 1, "Multiple refresh registrations found. Resolve them in Impactor.")
    if not matches:
        return None
    app, account = matches[0]
    require(account and account.get("team_id") == profile.bundle_id.rsplit(".", 1)[-1],
            "Refresh account does not match the signing team. Select the original team in Impactor.")
    target = Path(app["path"]).resolve()
    root = (cache / "refresh_store").resolve()
    require(target.is_relative_to(root) and target != root and target.is_dir(),
            "Refresh entry points outside the local Impactor cache or its app is missing.")
    info = plistlib.loads((target / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == profile.bundle_id, "Refresh cache has a different app identity.")
    due = datetime.fromisoformat(app["scheduled_refresh"].replace("Z", "+00:00"))
    require(due.tzinfo is not None, "Refresh entry has no time zone.")
    return target, int(info["CFBundleVersion"]), due


def sync_refresh_cache(cache, profile, signed_ipa, source):
    registration = refresh_registration(cache, profile)
    if registration is None:
        return False
    target, cached_build, due = registration
    build = int(source["CFBundleVersion"])
    require(build >= cached_build, "Refusing to replace the refresh cache with an older build.")
    if build == cached_build:
        return True
    require(due > datetime.now(timezone.utc) + timedelta(minutes=3),
            "Auto Refresh is due soon or running. Complete it in Impactor before updating its cache.")
    refresh_root = (cache / "refresh_store").resolve()
    with tempfile.TemporaryDirectory(prefix="flowstate-refresh-", dir=refresh_root) as staging:
        with zipfile.ZipFile(signed_ipa) as archive:
            prefix, info = package_info(archive, signed=True)
            require(info["CFBundleIdentifier"] == profile.bundle_id and int(info["CFBundleVersion"]) == build,
                    "Refresh package identity or build differs.")
            for member in archive.infolist():
                name = member.filename
                require((name == "Payload/" or name.startswith(prefix)) and "\\" not in name and ":" not in name
                        and ".." not in PurePosixPath(name).parts and not stat.S_ISLNK(member.external_attr >> 16),
                        "Unexpected file in the signed refresh package.")
            archive.extractall(staging)
        replacement = Path(staging) / prefix
        require(refresh_registration(cache, profile) == registration,
                "Refresh registration changed while preparing the update. Try again.")
        require(due > datetime.now(timezone.utc) + timedelta(minutes=3), "Auto Refresh became due during preparation.")
        previous = target.with_name(target.name + ".previous-" + uuid.uuid4().hex)
        # Retain the prior cache and keep the registered path unchanged, including the account and its schedule.
        require(previous.resolve().is_relative_to(refresh_root), "Invalid refresh cache backup path.")
        target.rename(previous)
        try:
            replacement.rename(target)
        except OSError:
            previous.rename(target)
            raise
    return True


def read_exact(connection, length):
    data = bytearray()
    while len(data) < length:
        chunk = connection.recv(length - len(data))
        require(chunk, "Apple device service closed its connection.")
        data.extend(chunk)
    return bytes(data)


def select_device(devices, serial):
    matches = [device for device in devices if device["Properties"].get("SerialNumber", "").lower() == serial.lower()]
    require(matches, "The profiled iPhone is not connected. Unlock it and connect via USB or paired Wi-Fi.")
    return min(matches, key=lambda device: device["Properties"].get("ConnectionType") != "USB")["DeviceID"]


def device_id(serial):
    request = plistlib.dumps({"MessageType": "ListDevices", "ClientVersionString": "FlowState Installer",
                              "ProgName": "FlowState Installer", "kLibUSBMuxVersion": 3})
    with socket.create_connection(("127.0.0.1", 27015), timeout=5) as connection:
        connection.sendall(struct.pack("<IIII", 16 + len(request), 1, 8, 1) + request)
        size, version, message, tag = struct.unpack("<IIII", read_exact(connection, 16))
        require(16 <= size <= 1024 * 1024 and (version, message, tag) == (1, 8, 1),
                "Unexpected Apple device service response.")
        devices = plistlib.loads(read_exact(connection, size - 16))["DeviceList"]
    return select_device(devices, serial)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--status", action="store_true", help="check cached signing expiry without installing")
    mode.add_argument("--sign-only", action="store_true", help="verify a local signature without installing")
    mode.add_argument("--sync-refresh", action="store_true", help="update an existing refresh cache for the already installed build")
    parser.add_argument("--ipa", type=Path)
    parser.add_argument("--sha256", help="expected checksum from the CI artifact")
    parser.add_argument("--cli", type=Path, default=DOWNLOADS / CLI_NAME)
    args = parser.parse_args()
    try:
        bundled_openssl = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Git/usr/bin/openssl.exe"
        openssl = str(bundled_openssl) if bundled_openssl.is_file() else shutil.which("openssl")
        require(openssl, "OpenSSL from Git for Windows is required.")
        now = datetime.now(timezone.utc)
        cache = Path(os.environ["APPDATA"]) / "PlumeImpactor"
        profile = cached_profile(cache, openssl, now)
        remaining = (profile.expiry - now).total_seconds() / 3600
        print(f"Local signing available until {profile.expiry.astimezone():%d %b %Y %H:%M %Z} ({remaining:.1f} hours).", flush=True)
        print("Apple profile renewal still requires a valid Impactor login.")
        if remaining <= 48:
            print("Renew in Impactor soon to avoid losing access to the installed app.")
        if args.status:
            registration = refresh_registration(cache, profile)
            if registration:
                _, build, due = registration
                print(f"Auto Refresh registered for build {build}; next scheduled {due.astimezone():%d %b %Y %H:%M %Z}.")
            else:
                print("No Auto Refresh registration. Enable it in Impactor when installing FlowState.")
            return 0
        path = staged_ipa(args.ipa)
        require(args.cli.is_file() and digest(args.cli) == CLI_SHA256,
                "Official Impactor 2.7.3 ARM64 plumesign CLI missing or checksum mismatch.")
        source, source_digest = verify_source(path, args.sha256)
        require(int(source["CFBundleVersion"]) >= profile.build, "Refusing to install a build older than the cached app.")
        print(f"Preparing FlowState {source['CFBundleShortVersionString']} (build {source['CFBundleVersion']}).", flush=True)
        with tempfile.TemporaryDirectory(prefix="flowstate-install-") as directory:
            scratch = Path(directory)
            cert = scratch / "certificate.pem"
            cert.write_bytes(run([openssl, "x509", "-inform", "DER"], profile.certificate))
            input_ipa = scratch / "FlowState-input.ipa"
            shutil.copyfile(path, input_ipa)
            require(digest(input_ipa) == source_digest, "Staged IPA changed during copying.")
            output = scratch / "FlowState-signed.ipa"
            run([str(args.cli), "sign", "--package", str(input_ipa), "--pem", str(cert), str(profile.key),
                 "--provision", str(profile.path), "--custom-identifier", profile.bundle_id, "--output", str(output)])
            verify_signed(output, source, profile, openssl, scratch)
            print("Verified signed identity, HealthKit, keychain and certificate.", flush=True)
            if args.sign_only:
                return 0
            require(profile.expiry > datetime.now(timezone.utc), "Profile expired during signing. Renew in Impactor.")
            target = None if args.sync_refresh else device_id(profile.device)
            updated = sync_refresh_cache(cache, profile, output, source)
            if updated:
                print("Auto Refresh cache matches this build; the existing renewal schedule is preserved.", flush=True)
            else:
                print("Auto Refresh is not registered. Enable it in Impactor with the same account.", flush=True)
            if args.sync_refresh:
                return 0 if updated else 1
            print("Installing on the profiled iPhone. Keep it connected and unlocked.", flush=True)
            run([str(args.cli), "device", "--udid", str(target), "--install", str(output)])
            print("Installation completed. Open FlowState and confirm the build in Diagnostics.")
        return 0
    except (InstallError, OSError, KeyError, ValueError, struct.error, zipfile.BadZipFile,
            plistlib.InvalidFileException, subprocess.TimeoutExpired) as error:
        # External tools can include account identifiers and local signing paths in errors.
        print(f"Installation stopped: {error}" if isinstance(error, InstallError) else
              f"Installation stopped ({type(error).__name__}). Check the IPA and local device connection.")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
