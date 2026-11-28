# Setup

Planned; nothing is built yet.

## Identity

- Display name `FlowState`. Source bundle ID `com.akshat.personal.flowstate`. Sideloadly adds a
  team suffix at signing. Record the final signed ID only in local, untracked notes.
- Version starts at `0.1.0` (build `1`). Every new IPA gets a new build number.

## Toolchain

- No local Mac. Windows for editing; GitHub Actions macOS runners for project generation,
  builds, tests and simulator screenshots. Pin the Xcode version in the workflow.
- `origin` is the public <https://github.com/akshatksingh18/flowstate> (public, so macOS minutes
  are free). Commits use the GitHub noreply address, set in this repo's local Git config.

## Signing and install

- Free Apple Personal Team through Sideloadly, the same route as WHOOP: an unsigned IPA from CI,
  signed and installed from Windows, with automatic refresh enabled. See WHOOP's
  `guides/IOS_SIDELOAD.md` for the procedure and its known stalls.
- Free signing allows three apps. FlowState takes the slot WHOOP uses; the AkshatOS hub and the
  SideStore pilot keep theirs.
- Capabilities: HealthKit (read and write, background delivery). No App Groups, extensions,
  push notifications or iCloud.

## WHOOP fallback

- The last WHOOP IPA stays in `../final-ipas/whoop/` (outside this repo); its README owns
  promotion. Reinstalling WHOOP needs its slot back.
