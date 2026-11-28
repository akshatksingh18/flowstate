# FlowState open work

Phases run in order; each ends at a gate Akshat confirms.

## 1. HealthKit sideload probe (current)

The make-or-break check. Apple lists HealthKit as available to free developer accounts, but
nobody documents whether Sideloadly keeps the entitlement when it signs with one.

- [ ] Ask Akshat before creating the GitHub repository (public, so macOS minutes are free).
- [ ] A minimal SwiftUI app: request read access (heart rate, HRV, sleep, steps, workouts) and
  write access (dietary energy, body mass), then show the latest value of each, with background
  delivery registered for one type.
- [ ] macOS workflow: generate the project, build an unsigned IPA, check its entitlements and
  payload, upload it as an artifact.
- [ ] Akshat sideloads it with Sideloadly into the slot WHOOP frees. Gate: the Health permission
  sheet appears, values read, a test weight writes and the app survives one seven-day refresh.
- [ ] If the gate fails: compare the paid Apple Developer Program and SideStore, and ask.

## 2. Foundations

- [ ] Settle the open decisions below that block code (storage, project generator).
- [ ] Source layout, HealthKit access layer, score engine skeleton with unit tests, CI with tests,
  simulator screenshots and the IPA build.
- [ ] Encrypted export/restore to Files, before any daily-use install.

## 3. Design

- [ ] Fresh design direction and full-page mockups (Today, Recovery, Strain, Sleep, Workouts,
  Food, Lift, Body/Progress, Trends) with synthetic data and switchable options. Build only after
  Akshat picks.

## 4. Features, in order

- [ ] Today, Recovery, Strain, Sleep (score formulas reviewed with Akshat first; see
  [research](research/healthkit-data.md#score-inputs)).
- [ ] Workouts imported from Apple's Workout app.
- [ ] Food diary with barcode lookup and Health write-back.
- [ ] Lift log.
- [ ] Body and Progress.
- [ ] Trends.

## 5. Daily use

- [ ] Phone checks per feature, the seven-day refresh, restore from export, then WHOOP's slot is
  formally retired (its IPA stays cached).

## Open decisions

- **Storage** for food, lifts and body: SwiftData (native, no dependency; recommended) or SQLite.
- **Project generator:** XcodeGen in CI (recommended: a readable `project.yml` instead of
  hand-edited Xcode files on Windows) or a checked-in Xcode project.
- **Maintenance calories:** keep WHOOP's conservative Budget (resting + steps + runs +
  digestion), or use Apple's active plus basal energy, or show both.
- **Lift log in Health:** save each lift session as a strength workout in Apple Health or keep it
  in-app only.
- **Minimum iOS:** iOS 27 only (RMSSD type, if it exists) or also iOS 26.
- **Design direction:** chosen in phase 3.
