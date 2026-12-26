# Setup

FlowState 0.67.1 build 98 (`39d7d7a`): both IPAs were built, signed and checked in a
[single-Mac run](https://github.com/akshatksingh18/flowstate/actions/runs/51700204771) whose simulator never
answered, twice, so its tests didn't start. [A run by hand](https://github.com/akshatksingh18/flowstate/actions/runs/51739605738)
on the same commit passed all 807 tests on `macos-26`, and its 11 captures of the changed screens were reviewed.
[Docs](https://github.com/akshatksingh18/flowstate/actions/runs/51700204432) passed. The full screenshot matrix
and the Widget Check probe weren't run. Build 98 is on the spare iPhone with
made-up data, where its fixes were checked by hand (ROADMAP.md, Iteration 29).

- Plain SHA-256 `808dfaf32ccb729e129a1b8496dd5e9a53f2e40780b461eae6f9bd9dd58fd1aa`
- Widgets SHA-256 `863528c5e65f32b4114df4c895778b6746a540a35bda3948441ae27e951e8955`

Installed: build 94 (`c894443`). IPA Installer put its plain IPA over build 93 on Dec 23, 2026, with
HealthKit and background delivery granted (profile expires Dec 30). Akshat confirmed the data was
kept; [device review](todo.md) is open.

## Identity

- Display name `FlowState`. Source bundle ID `com.akshat.personal.flowstate`. The signer may add a
  team suffix at signing. Record the final signed ID only in local, untracked notes.
- Version and build: `project.yml`. Every new IPA gets a new build number.

## Toolchain

- No local Mac. Windows for editing; GitHub Actions for everything else:
  `.github/workflows/ios.yml` runs on every push except docs- or mockup-only ones, on pull requests and on
  demand. The app targets iOS 26. Device IPAs, Widget Check and preview runs use Xcode
  27.2 on `xcode-27`. The full run compiles all app tests there with build-for-testing,
  and runs the suite independently on `macos-26` with Xcode 26.6. The iOS 26 SDK lacks
  HealthKit's RMSSD type, so that simulator uses the existing empty iOS 26 response.
  Device builds retain the iOS 27 HealthKit read. `.github/actions/prepare/` selects
  Xcode and XcodeGen 2.46.0. `.github/actionlint.yaml` names the newer runner for lint.
  **Screenshots 1–4 of 4** use the same iOS 26 simulator toolchain, two parts at a time.
  Each part builds the Debug simulator app and takes every fourth shot of `scripts/screenshots.sh`: every tab
  (top and end), Settings, Lifts, the score pages, a run, the split, weigh-ins and pages in miles and
  kJ (`-FlowStateUnits mi-kJ`) in demo mode (synthetic data only; the switches are in `App/DemoMode.swift`).
  Settings opens Units, Privacy and Backup by name. Exercise swap waits for workout history.
  Tags waits for the 90-day analysis. Body expands weekly change and Train shows history in miles.
  Each launch waits up to 30 seconds for a fresh ready file (`DemoReady` in
  `Features/Root/DemoPage.swift`). Only then can it capture a screenshot. Each part logs
  its count, time and readiness timeouts. A failed launch, timeout or capture retries the same screen,
  restarting the simulator and restoring text size before the third attempt. Missing images
  fail the part. A status-bar override timeout leaves the simulator clock as is. Each part uploads partial results and replaces them on a retry.
  A push whose tip commit starts with `[preview]` uses one Mac when runner capacity is tight.
  It builds and checks both IPAs, runs the full test suite, then captures the main tabs and selected
  expanded and large-text states using the tested simulator app. These include support, meal
  portions, swap, planning, weekly review, status and text export. Other pushes keep the full matrix.
  To check a few screens, run the workflow by hand with `only` set to their names
  (`gh workflow run ios.yml -f only="food-large today"`; add `-f tests=true` for the unit tests): one part, no IPA, about 10
  minutes. A last Linux job merges the parts into
  `flowstate-screenshots-<run>` (kept 14 days). **Build and package the IPA** builds the device app, ad-hoc signs it with `Support/FlowState.entitlements`, checks the bundle
  with `scripts/check-app.py`, then builds the widget extension (scheme `FlowStateWidget`), adds it
  to a copy with Live Activities on, signs both with `Support/FlowStateWidget.entitlements` and
  `Support/FlowState-widgets.entitlements` and checks it with `check-app.py --widgets`. It uploads
  `flowstate-ipa-<run>` (the IPA, `SHA256SUMS`, `build-info.txt`; kept 14 days). On `probe/` branches and on demand, its `widget-check` job
  tests and builds the separate Widget Check app (scheme `WidgetCheck`), ad-hoc signs its widget
  extension and app with `Support/WidgetCheck.entitlements`, checks them with
  `scripts/check-widget-check.py` and uploads `flowstate-widget-check-<run>`
  (`FlowState-widget-check.ipa`; todo.md 3.10).
- `.github/workflows/docs.yml` runs `scripts/check-docs.py` on Linux on every push, docs-only ones
  included; run it locally with `python -I scripts/check-docs.py` before committing doc edits.
- The ad-hoc signature is there so the signer can see which capabilities to request: an
  unsigned binary carries no entitlements.
- `origin` is the public <https://github.com/akshatksingh18/flowstate> (public, so macOS minutes
  are free). Commits use the GitHub noreply address, set in this repo's local Git config.

## Signing and install

- Free Apple Personal Team. Apple's
  [capability table](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)
  lists HealthKit for free "Apple Developer" accounts; push notifications, Time Sensitive
  Notifications and HealthKit Estimate Recalibration are not. **Sideloadly does not work for FlowState:** it never enables
  HealthKit on the App ID, so its profile carries only `get-task-allow` (probe result, build 1).
- Signer: Impactor (open source, native Windows ARM64 build), with default options: no custom
  entitlements file, Mode Install, Signing Apple ID. It reads the binary's
  entitlements and enables each matching capability on the App ID unless the capability is on
  its free-account blocklist; HealthKit is not on it. On the phone its profile grants HealthKit
  and background delivery. With a free
  account it may revoke an existing certificate to make its own, which would stop the
  Sideloadly-signed WHOOP until it is re-signed. Refresh is from the computer,
  every seven days. Pilot copy: v2.7.3 `Impactor-windows-arm64-portable.exe` from the
  `claration/impactor` GitHub release, SHA-256
  `ef4a1fdceece04b35a14b099c336bc24fb81489a3297fca38727b34a754fc4a7` (matches the release
  digest), in `../installers/impactor-2.7.3/`. It needs Apple's device drivers (iTunes or Apple
  Devices), as Sideloadly does.
- **IPA Installer** (`../ipa-installer/`, its `setup.md`) installs and renews FlowState; its first
  automatic renewal is unverified. Impactor holds no FlowState refresh entry; do not enable Auto
  Refresh there, since it could put an older build back. `install-flowstate.py --status` reads only
  Impactor's cache, not the phone. The Impactor notes below apply to it as the fallback signer.
- When Impactor fails before signing with an Anisette response decoding error, check
  `https://mac-ani.jkcoxson.com/v3/client_info` for an HTTP 200 JSON response containing
  `client_info` and `user_agent`. An HTTP 502 is a signing-service failure. Retry once it
  recovers using the same Apple ID and existing app. Impactor's Reset Anisette deletes
  its local provisioning state and cannot restore a remote service.
- Developer API error 1100 means the Apple developer session has expired. Impactor's [refresh daemon](https://github.com/claration/impactor/blob/v2.7.3/apps/plumeimpactor/src/refresh.rs)
  uses the cached Apple login. In Settings, Add Account with the same Apple ID replaces the expired
  session while retaining the refresh entry. The [Personal Team profile](https://developer.apple.com/help/account/basics/about-your-developer-account)
  expires every seven days; the daemon checks every three minutes and schedules renewal three days
  before expiry. Staging a download leaves the existing refresh registration unchanged. Impactor starts
  in the tray at Windows sign-in. Keep the computer awake and the phone reachable over paired Wi-Fi
  or USB. If error 1100 returns, sign in again.
- IPA Installer (its own project) installs and renews FlowState. `scripts/install-flowstate.cmd` can't sign the
  widgets, so it serves only IPAs without them, up to build 99's plain one. Install checks the
  staged IPA against the CI checksum, verifies the cached signing identity, certificate,
  keychain groups and HealthKit entitlements, and targets the profiled iPhone over its paired
  connection. It keeps any existing Auto Refresh cache aligned with the staged build, retaining
  the account, schedule and prior cached app; it refuses a downgrade or cache change when renewal
  is due. Check signing expiry and refresh schedule or verify without installing through the same menu. Requires
  Python, Git for Windows (OpenSSL) and `plumesign-windows-arm64.exe` from the
  [Impactor v2.7.3 release](https://github.com/claration/impactor/releases/tag/v2.7.3) in the IPA
  staging folder (`Downloads/IPAs`); the script pins its SHA-256. Run
  `python -I scripts/install-flowstate.py --help` for a custom IPA, checksum or CLI path.
  Use `--sync-refresh` to update an existing refresh registration for an already installed build.
  The local installer uses the existing expiry, creates no new registration and never requests
  Apple credentials or revokes certificates. Targeted tests use
  `python -IB scripts/test-install-flowstate.py`.
- Fallback: the paid Apple Developer Program. HealthKit is then enabled on the App ID in the
  developer portal, and profiles last a year.
- Free signing allows three apps. FlowState takes one free slot and WHOOP stays installed while
  FlowState is tested.
- WorkoutKit scheduling adds no entitlement or Info.plist key (Apple's docs name none); whether
  free signing allows it is Diagnostics → Planned workouts (todo.md 3.7).
- Capabilities: HealthKit (read and write, background delivery); no push notifications or iCloud.
  One IPA per build, with the widget extension (`com.akshat.personal.flowstate.widget`), the App Group
  `group.com.akshat.personal.flowstate` (the signer appends the team; code reads the granted name from the
  profile) and Live Activities; free signing grants all three. A second IPA of the same build would tie with it
  when IPA Installer renews. On a first install Apple may report the new App Group as not available for a
  minute; a later try worked.
- Candidate IPAs go to `../final-ipas/flowstate/testing/` (its README owns promotion). Installed
  with Impactor on Nov 30, 2026 (profile expires Dec 7, 2026): 0.13.0 build 16 from
  `7ac7bb9`, SHA-256
  `0a4aa4933bf68facfb32425006befb1e8f6f971146fce4338b52a6154a5b7a82`. Installing the
  same IPA over itself kept the data. Impactor signs as the source ID plus the team ID and
  sends an upgrade. Build 1's First launch did not reach build 16. The cause is unknown.
  Package checksums for recovery, SHA-256
  - Build 94 from `c894443`, plain
    `55869235bae98a2f314b5364fcd9ce4259fee608353f7e705429f39331d782cb`, widgets
    `01e1b3f6eef4ab63782cbcced6299131f6ee9650dad91a5b2e3f1f85606b7d94`.
  - Build 93 from `5ebd4be`, plain
    `590cd51bd7023233436210182686ae811a9f7d607e8cbd5bcc47cd4f95bbb2ed`, widgets
    `9094ea561d75771e196c669480886f39b5ae2e626a775199ac8dd96f0c091ff3`.
  - Build 92 from `174e775`, plain
    `5c1b43fd01e9986ee1b9217f3ee4647bb745f0ac014bbaa8b2db633954250179`, widgets
    `4fac7b9a13d63729a8226457c56a0c177a641bb9f63cf472ae2e7bd4849b3f92`.
  - Build 91 from `c9984a6`, plain
    `45be49ad5fa51392e751469ca8917fec778e12a70d3e5ac6e80e4409f8c521c9`, widgets
    `7266bec8f9b61b39b721a1b0907fb9430c8b27ef7ecb59caeec4800f97263b09`.
  - Build 83 from `c1bba46`, plain
    `7f768f01f8ed2960156fbee874bcde598352fc54cf3e686230f78f5c0c9b9652`, widgets
    `87876d5c2dc7529263ce6add959eefd56d22a594db0aee34bcbd15389760372d`.
  - Build 82 from `e232621`, plain
    `1a3a7a60fc343ffb0daf7030e845bcf336bdff7e8faf94c4ec297a8458adfe35`.

## Probe test

1. In IPA Installer, install the newest IPA over the installed FlowState with the same Apple ID, never
   deleting it first; a re-install of the same IPA keeps the data. Export a backup beforehand.
2. Open Settings → App status → Diagnostics. Under Signing, HealthKit and background delivery are granted and Build shows
   the new version.
3. Tap Request Health access and allow everything: newer builds ask for more types than build 1.
4. Under Sync, Background delivery reads Registered for 14 types and Status shows synced days;
   Daily inputs lists the stored days (steps and energy only until the Watch is worn); Health
   write-back shows Wrote 0, removed 0 until food or a weigh-in is logged.
5. Tap the write test: it saves a 70 kg weight, reads it back and deletes it.
6. Verify IPA Installer's renewal advances the profile expiry before the seven days run out.
   Afterwards, First launch keeps its date and the Background wakes count has risen.
7. Check WHOOP still opens; re-sign it in Sideloadly if a certificate was revoked.

If Signing shows HealthKit not granted, or the access request fails, the free route does not
work; phase 1's fallback applies (todo.md).

## WHOOP fallback

- The last WHOOP IPA stays in `../final-ipas/whoop/` (outside this repo); its README owns
  promotion. Reinstalling WHOOP needs its slot back.
