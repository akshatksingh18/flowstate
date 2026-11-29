# FlowState

Akshat's personal iPhone fitness app, built natively in SwiftUI. Apple Watch data comes from
Apple Health (HealthKit). The app adds what Apple's own apps don't have: a food diary, a lift log,
body tracking and Progress, plus its own Recovery, Strain and Sleep scores computed from the Watch
data. No backend, account, telemetry or LLM calls.

**Status:** Phase 2 foundations. 0.2.0 (build 2) adds Health sync with background delivery,
per-day inputs in SwiftData and the encrypted backup engine; build 1 is installed (Impactor,
HealthKit granted). The phase 1 gate waits on the Watch (todo.md); mockups follow.

## Files

- `architecture.md` — read before any design or code choice: the accepted decisions and why.
- `features.md` — read before adding or changing a feature: accepted scope at launch and what
  is out.
- `todo.md` — read before planning work: ordered phases, their gates and open decisions.
- `setup.md` — read before building, signing or installing: identity, toolchain, CI, sideload,
  WHOOP fallback.
- `research/healthkit-data.md` — read before score or data work: what the Watch records through
  HealthKit, how often, and the checks still open. Temporary; fold its conclusions into
  `architecture.md`.
- `README.md` — public overview.
- `project.yml` — XcodeGen spec: targets, bundle ID, version, Info.plist keys. CI generates the
  Xcode project from it; never commit a generated `.xcodeproj`.
- `FlowState/` — app source: `App/`, `Health/` (HealthKit reads and sync), `Scores/` (pure
  daily-input math), `Store/` (SwiftData, backup), `Probe/` (diagnostic screen); layout in
  `architecture.md`. `Support/FlowState.entitlements` — HealthKit capabilities, applied by the
  CI ad-hoc signature.
- `Tests/` — unit tests, run on the simulator in CI.
- `scripts/check-app.py` — bundle and IPA check (identity, usage strings, exact entitlements, no
  profile or extensions); runs in CI.
- `.github/workflows/ios.yml` — workflow lint, then macOS: generate, test, build, ad-hoc sign,
  package and upload the IPA.

## Working agreement

- **Reference, not a fork:** the paused WHOOP app (`../whoop/build/worktrees/build95-repairs/`)
  is a reference for formulas, food/lift/body flows and the CI/sideload pipeline
  (`metrics-map.md`, `rules.md`, `setup.md`, `guides/IOS_SIDELOAD.md`,
  `.github/workflows/personal-ios.yml`). Copy ideas, not Flutter code. Never change WHOOP from
  here: it is the fallback if the Watch goes back.
- **Apple Health is the source** for Watch measurements. Read them, never copy them into our own
  store as truth. The app stores only what it owns (food, lifts, body, its computed scores).
- **Honest numbers:** missing data stays missing, estimates are labelled, and every score shows
  its inputs. No score is shown without enough data.
- **Mockups before UI:** show full pages with synthetic data and switchable options, build only
  after Akshat picks. Fresh design; WHOOP's `DESIGN.md` does not apply.
- **Cloud builds:** there is no local Mac. Builds, tests and simulator screenshots run on GitHub
  Actions macOS. Every push passes the root GitHub privacy gate, and the repo carries no personal
  data, Apple team ID or local user paths.
- **Ask first** before adding a dependency or any network request beyond the barcode lookup.
- Index every new working file under `## Files` in the same edit, and update the owning doc with
  each material change.
