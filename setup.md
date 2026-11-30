# Setup

0.13.0 (build 16), signed by Impactor, is installed with HealthKit granted; Sideloadly signing
gets no HealthKit.

## Identity

- Display name `FlowState`. Source bundle ID `com.akshat.personal.flowstate`. The signer may add a
  team suffix at signing. Record the final signed ID only in local, untracked notes.
- Version and build: `project.yml`. Every new IPA gets a new build number.

## Toolchain

- No local Mac. Windows for editing; GitHub Actions for everything else:
  `.github/workflows/ios.yml` runs on every push except docs-only ones, on pull requests and on
  demand. It lints the workflow, then on `macos-26` with Xcode 26.6 and XcodeGen 2.46.0 (both
  pinned in the workflow) generates the project, runs the unit tests on a simulator, screenshots
  every tab (top and end), Settings, Lifts, the score pages, a run, the split, weigh-ins and pages in miles and kJ (`-FlowStateUnits mi-kJ`) from that simulator build in demo mode (`flowstate-screenshots-<run>`, kept 14 days;
  synthetic data only, see `App/DemoData.swift`), builds the device app, ad-hoc signs it with `Support/FlowState.entitlements`, checks the bundle and IPA
  with `scripts/check-app.py` and uploads `flowstate-ipa-<run>` (IPA, `SHA256SUMS`,
  `build-info.txt`; kept 14 days).
- The ad-hoc signature is there so the signer can see which capabilities to request: an
  unsigned binary carries no entitlements.
- `origin` is the public <https://github.com/akshatksingh18/flowstate> (public, so macOS minutes
  are free). Commits use the GitHub noreply address, set in this repo's local Git config.

## Signing and install

- Free Apple Personal Team. **Sideloadly does not work for FlowState:** it never enables
  HealthKit on the App ID, so its profile carries only `get-task-allow` (probe result, build 1).
- Signer: Impactor (open source, native Windows ARM64 build), with default options: no custom
  entitlements file, Mode Install, Signing Apple ID, Auto Refresh off. It reads the binary's
  entitlements and enables each matching capability on the App ID unless the capability is on
  its free-account blocklist; HealthKit is not on it. On the phone its profile grants HealthKit
  and background delivery. With a free
  account it may revoke an existing certificate to make its own, which would stop the
  Sideloadly-signed AkshatOS and WHOOP until they are re-signed. Refresh is from the computer,
  every seven days. Pilot copy: v2.7.3 `Impactor-windows-arm64-portable.exe` from the
  `claration/impactor` GitHub release, SHA-256
  `ef4a1fdceece04b35a14b099c336bc24fb81489a3297fca38727b34a754fc4a7` (matches the release
  digest), in `../installers/impactor-2.7.3/`. It needs Apple's device drivers (iTunes or Apple
  Devices), as Sideloadly does.
- Fallback: the paid Apple Developer Program. HealthKit is then enabled on the App ID in the
  developer portal, and profiles last a year.
- Free signing allows three apps. The phone has AkshatOS and WHOOP, so FlowState takes the free
  third slot and WHOOP stays installed while FlowState is tested. The SideStore pilot then has no
  slot until WHOOP is retired (phase 5).
- Capabilities: HealthKit (read and write, background delivery). No App Groups, extensions,
  push notifications or iCloud.
- Candidate IPAs go to `../final-ipas/flowstate/testing/` (its README owns promotion). Installed
  with Impactor on Nov 30, 2026 (profile expires Dec 7, 2026): 0.13.0 build 16 from
  `7ac7bb9`, run `46430730685`, SHA-256
  `0a4aa4933bf68facfb32425006befb1e8f6f971146fce4338b52a6154a5b7a82`. Its First launch reads
  Nov 30, though build 1 (Nov 28) used the same key and source bundle ID and Akshat installed over
  it. Cause unknown: FlowState never clears that key, and Impactor v2.7.3 signs as the source ID
  plus the team ID and sends an upgrade, which should keep the data (todo.md phase 1).

## Probe test

1. In Impactor, install the newest IPA over the installed FlowState with the same Apple ID, never
   deleting it first. That the app keeps its data is unproven: export a backup beforehand.
2. Open FlowState, then Today's gear and Diagnostics. Under Signing, HealthKit and background delivery are granted and Build shows
   the new version.
3. Tap Request Health access and allow everything: newer builds ask for more types than build 1.
4. Under Sync, Background delivery reads Registered for 14 types and Status shows synced days;
   Daily inputs lists the stored days (steps and energy only until the Watch is worn); Health
   write-back shows Wrote 0, removed 0 until food or a weigh-in is logged.
5. Tap the write test: it saves a 70 kg weight, reads it back and deletes it.
6. Re-sign it from Impactor before the seven days run out. Afterwards, First launch keeps its
   date and the Background wakes count has risen.
7. Check AkshatOS and WHOOP still open; re-sign them in Sideloadly if a certificate was revoked.

If Signing shows HealthKit not granted, or the access request fails, the free route does not
work; phase 1's fallback applies (todo.md).

## WHOOP fallback

- The last WHOOP IPA stays in `../final-ipas/whoop/` (outside this repo); its README owns
  promotion. Reinstalling WHOOP needs its slot back.
