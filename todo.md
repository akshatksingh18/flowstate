# FlowState open work

Phases run in order; each ends at a gate Akshat confirms.

## 1. HealthKit sideload probe (gate open, waits on the Watch)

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
- [x] Impactor route signs it with HealthKit: the profile grants HealthKit and background
  delivery, the permission sheet appears, both write types are allowed, body weight and steps
  read, and heart-rate background delivery registers ([setup.md](setup.md#probe-test)).
- [ ] Rest of the gate: Watch heart rate, HRV, resting HR, sleep and workouts read (all showed
  No data on first run); the test weight writes, reads back and deletes; background wakes rise;
  the app keeps its data through one Impactor re-sign before Dec 5, 2026.
- [ ] If the gate still fails: the paid Apple Developer Program (one-year profiles), bought by
  Akshat.

## 2. Foundations (current, alongside the phase 1 gate)

- [x] Decisions that block code: SwiftData, XcodeGen in CI, iOS 26 with computed RMSSD
  ([architecture.md](architecture.md)).
- [x] 0.2.0 (build 2): source layout, Health sync with background delivery, per-day daily inputs
  (sleep nights, overnight RMSSD and vitals, activity) in a versioned SwiftData store, the probe
  screen showing sync state and stored days, 51 unit tests green in CI (commit `29b7925`, run
  `46214371992`, artifact `flowstate-ipa-3`).
- [x] 0.3.0 (build 3): owned-data engines without UI: the record store (schema v2), food diary
  with saved meals and goals, Open Food Facts lookup, lift log and progress, body weight,
  measurements, photos and goal phases, Health write-back for food and weight, backup format 2
  (commit `dcd6b62`, run `46216532080`, 86 tests green, artifact `flowstate-ipa-4`).
- [x] Encrypted export/restore engine, tested; its Files picker comes with the designed Settings
  screen (phase 3), before any daily-use install.
- [ ] Install 0.2.0 with Impactor and allow the new Health types ([setup.md](setup.md#probe-test)).
- [ ] With the Watch: real nights fill the daily inputs; sleep totals match Apple's Health app
  and overnight RMSSD is plausible next to Apple's SDNN.
- [ ] Simulator screenshots in CI, once there are designed screens.

## 3. Design

- [x] Full-page mockups drafted in [mockups/phase3.html](mockups/phase3.html): every page with
  synthetic data beside the probe; thirteen looks (presets) over switchable style, palette, Today
  layout, score visual, glow, background, type and tab bar, plus idea cards outside the scope.
  Default: Jewel night, WHOOP's panels and family colours in a brighter dark (Akshat found the
  brown version dull); Jewel black, Forest night and Earth day (WHOOP light) sit beside it.
- [x] Akshat's picks, shown as the "Akshat's pick" look (the mock's default): Jewel black, Today
  stacked, ring scores, flat, colour mesh, mono numbers and titles, floating dock. Claude's calls
  where he had no preference: Panels style, Recovery in green/yellow/red, tabs Today · Train
  (Workouts/Lifts) · Food · Body · Trends, and seven recommended idea cards.
- [ ] Akshat confirms the mock and the idea cards that join the scope; then the picks go into
  architecture.md (and features.md for ideas), and screens are built.

## 4. Features, in order

The food, lift and body engines exist (0.3.0); each feature adds its designed screens.

- [x] Recovery, Strain, Sleep and maintenance formulas accepted, source-checked and coded with
  tests in 0.4.0 ([architecture.md](architecture.md#scores)); the probe shows them per day
  (commit `6a51d9f`, run `46265967795`, 118 tests green, artifact `flowstate-ipa-5`).
- [ ] With the Watch: the scores' waiting states clear on schedule (14 nights, 7 quiet days)
  and the 10 min heart-rate cover holds on Akshat's Watch.
- [ ] Today, Recovery, Strain, Sleep screens.
- [ ] Workouts imported from Apple's Workout app.
- [ ] Food diary with barcode lookup and Health write-back, with the maintenance estimate beside
  the goal.
- [ ] Lift log.
- [ ] Body and Progress.
- [ ] Trends.

## 5. Daily use

- [ ] Phone checks per feature, the seven-day refresh, restore from export, then WHOOP's slot is
  formally retired (its IPA stays cached).

## Open decisions

- **Lift log in Health:** save each lift session as a strength workout in Apple Health or keep it
  in-app only.
- **Design direction:** Akshat picks from the phase 3 mockups.
