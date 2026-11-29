# FlowState open work

Phases run in order; each ends at a gate Akshat confirms.

## 1. HealthKit sideload probe (current)

The make-or-break check. Apple's supported-capabilities table lists HealthKit for the free Apple
Developer membership; the question is which free signer enables it on the App ID.

- [x] A minimal SwiftUI app: request read access (heart rate, HRV, resting HR, sleep, steps,
  body weight, workouts) and write access (dietary energy, body mass), show the latest value of
  each, write, read back and delete a test weight, and register heart-rate background delivery.
  Its Signing section shows whether the installed profile grants HealthKit.
- [x] macOS workflow: generate the project, run unit tests, build, ad-hoc sign with the HealthKit
  entitlements, check bundle and IPA, upload the artifact. First green run: `46210445699`.
- [x] Sideloadly route: **failed.** It installed into the free third slot, but its profile holds
  only `get-task-allow`; every Health call fails with the missing-HealthKit-entitlement error.
- [ ] Impactor route (chosen; installer downloaded): re-sign the same IPA with Impactor
  ([setup.md](setup.md#probe-test)). Gate: Signing shows HealthKit granted, the Health permission
  sheet appears, values read, a test weight writes and the app survives one seven-day refresh.
- [ ] If Impactor fails too: the paid Apple Developer Program (HealthKit on the App ID, one-year
  profiles), bought by Akshat.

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
- **Project generator:** XcodeGen in CI is in use from phase 1 (the recommended option, the same
  pinned setup as AkshatOS); a checked-in Xcode project stays the alternative until Akshat
  confirms.
- **Maintenance calories:** keep WHOOP's conservative Budget (resting + steps + runs +
  digestion), or use Apple's active plus basal energy, or show both.
- **Lift log in Health:** save each lift session as a strength workout in Apple Health or keep it
  in-app only.
- **Minimum iOS:** iOS 27 only (RMSSD type, if it exists) or also iOS 26. The probe targets
  iOS 26.0 because CI builds with Xcode 26.6.
- **Design direction:** chosen in phase 3.
