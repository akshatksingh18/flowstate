# Setup

The phase 1 probe builds in CI; nothing is installed yet.

## Identity

- Display name `FlowState`. Source bundle ID `com.akshat.personal.flowstate`. Sideloadly adds a
  team suffix at signing. Record the final signed ID only in local, untracked notes.
- Version starts at `0.1.0` (build `1`). Every new IPA gets a new build number.

## Toolchain

- No local Mac. Windows for editing; GitHub Actions for everything else:
  `.github/workflows/ios.yml` runs on every push except docs-only ones, on pull requests and on
  demand. It lints the workflow, then on `macos-26` with Xcode 26.6 and XcodeGen 2.46.0 (both
  pinned in the workflow) generates the project, runs the unit tests on a simulator, builds the
  device app, ad-hoc signs it with `Support/FlowState.entitlements`, checks the bundle and IPA
  with `scripts/check-app.py` and uploads `flowstate-ipa-<run>` (IPA, `SHA256SUMS`,
  `build-info.txt`; kept 14 days).
- The ad-hoc signature is there so Sideloadly can see which capabilities to request: an
  unsigned binary carries no entitlements.
- `origin` is the public <https://github.com/akshatksingh18/flowstate> (public, so macOS minutes
  are free). Commits use the GitHub noreply address, set in this repo's local Git config.

## Signing and install

- Free Apple Personal Team through Sideloadly, the same route as WHOOP: an unsigned IPA from CI,
  signed and installed from Windows, with automatic refresh enabled. See WHOOP's
  `guides/IOS_SIDELOAD.md` for the procedure and its known stalls.
- Free signing allows three apps. The phone has AkshatOS and WHOOP, so FlowState takes the free
  third slot and WHOOP stays installed while FlowState is tested. The SideStore pilot then has no
  slot until WHOOP is retired (phase 5).
- Capabilities: HealthKit (read and write, background delivery). No App Groups, extensions,
  push notifications or iCloud.
- Candidate IPAs go to `../final-ipas/flowstate/testing/` (its README owns promotion). Current:
  0.1.0 build 1 from `53c4fb1`, run `46210445699`, SHA-256
  `bd3ac1f50f104b598509b47ea42f4ad2837c6c92224825fd71de72a9ad8c9db9`; not installed yet.

## Probe test

1. Check the phone has a free slot (AkshatOS and WHOOP use two of three). If all three are
   taken, delete WHOOP (its IPA stays cached) and remove its Sideloadly automatic refresh.
2. In Sideloadly, sign and install the cached FlowState IPA with automatic refresh on.
3. Open FlowState. Under Signing, note whether HealthKit and background delivery are granted.
4. Tap Request Health access and allow everything; the values appear under Latest values.
5. Tap the write test: it saves a 70 kg weight, reads it back and deletes it.
6. Leave the app installed through one automatic refresh. Afterwards, First launch keeps its
   date and the Background wakes count has risen.

If Signing shows HealthKit not granted, or the access request fails, the free route does not
work; phase 1's fallback applies (todo.md).

## WHOOP fallback

- The last WHOOP IPA stays in `../final-ipas/whoop/` (outside this repo); its README owns
  promotion. Reinstalling WHOOP needs its slot back.
