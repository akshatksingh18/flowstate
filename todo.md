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
- [x] Build 16 on the phone (Nov 30, 2026): profile grants HealthKit and background delivery, all
  seven write types are allowed, delivery registers for 14 types, a sync runs, the test weight
  writes, reads back and deletes, steps, distance, body weight and the profile read, and write-back
  reports removing one value it had written.
- [x] The app keeps its data through an Impactor re-install of the same IPA: First launch and a
  logged food both stayed (Akshat, Nov 30, 2026; [setup.md](setup.md#signing-and-install)).
- [ ] Rest of the gate: Watch heart rate, HRV, resting HR, sleep and workouts read (all showed
  No data on first run); background wakes rise (0 so far).
- [ ] With the Watch: the first 35-day sync (a few hundred thousand samples) finishes, shows today
  early and carries on after the app is closed midway (covered by tests only in build 22).
- [ ] Build 17 or later, installed over build 16, keeps its data (build 1's did not reach 16); the
  store's upgrade from build 16 is tested from 0.28.2.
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
- [x] Encrypted export/restore engine, tested; Settings exports to and restores from Files
  (0.10.0).
- [x] Build 16 installed with Impactor and the new Health types allowed.
- [ ] With the Watch: real nights fill the daily inputs; sleep totals match Apple's Health app
  and overnight RMSSD is plausible next to Apple's SDNN.
- [x] Simulator screenshots in CI: every tab and Train's Lifts page in demo mode
  ([setup.md](setup.md#toolchain)) (commit `0011891`, run `46332128582`, artifact `flowstate-screenshots-23`).

## 3. Design

- [x] Full-page mockups drafted in [mockups/phase3.html](mockups/phase3.html): every page with
  synthetic data beside the probe; thirteen looks (presets) over switchable style, palette, Today
  layout, score visual, glow, background, type and tab bar, plus idea cards outside the scope.
  Default: the "Accepted" look; Jewel night, Jewel black, Forest night and Earth day (WHOOP
  light) sit beside it for comparison.
- [x] Design accepted: the "Accepted" look in the mockups (the default), recorded in
  [design.md](design.md#look); seven idea cards and the weekly calorie bank
  joined the scope ([features.md](features.md#added-from-the-mockups)).
- [x] Settings page mocked (week start, calorie bank spread, goals, sleep target, units, Health
  writes, barcode lookup, backup, signing, diagnostics) and accepted.
- [x] Look changed to Claude cards on cocoa ([design.md](design.md#look), [mockups/today.html](mockups/today.html)).

## 4. Features, in order

The food, lift and body engines exist (0.3.0); each feature adds its designed screens, with its
accepted mockup ideas.

- [x] Recovery, Strain, Sleep and maintenance formulas accepted, source-checked and coded with
  tests in 0.4.0 ([scores.md](scores.md)); the probe shows them per day
  (commit `6a51d9f`, run `46265967795`, 118 tests green, artifact `flowstate-ipa-5`).
- [ ] With the Watch: the scores' waiting states clear on schedule (14 nights, 7 quiet days)
  and the 10 min heart-rate cover holds on Akshat's Watch.
- [x] Today, Recovery, Strain, Sleep screens in 0.5.0, in the accepted look: the dock with
  placeholder Train, Food, Body and Trends tabs, the probe as Today's diagnostics sheet, and the
  week's first day (Monday by default) and sleep target read from stored preferences (commit
  `ae01d22`, run `46277846218`, 131 tests green, artifact `flowstate-ipa-14`).
- [ ] With the Watch: the four screens read right on the phone (rings, charts, waiting states).
- [x] Today's streaks, records and milestones in 0.11.0 ([design.md](design.md#look))
  (commit `c43ded2`, run `46346254700`, 230 tests green, artifact `flowstate-ipa-25`).
  The `today-end.png` shot shows both panels.
- [x] Page ends clear of the dock in 0.11.1 (`dockPage` on every tab and the pages pushed from them;
  `today-end.png` and `lifts-end.png` checked) (commit `583640e`, run `46356491719`, 230 tests green,
  artifact `flowstate-ipa-30`). Don't install `c46eef1` or `8b51481`: Settings didn't open there.
- [x] Today's calorie line in 0.12.0, with demo shots of every page (commit `44be37a`, run
  `46405499925`, 234 tests green, artifact `flowstate-ipa-31`).
- [x] Sleep's stage timeline in 0.12.1, with the layout faults those shots showed fixed (commit
  `e0adc7e`, run `46409543101`, 238 tests green, artifact `flowstate-ipa-32`).
- [x] Room for the last date on charts in 0.12.2, and a demo page push that retries (commit
  `9e8fde4`, run `46416142556`, 238 tests green, artifact `flowstate-ipa-34`, all 26 shots right).
- [x] Distance (km or mi) and energy (kcal or kJ) units in 0.13.0, and demo page pushes that survive
  a slow simulator (commit `7ac7bb9`, run `46430730685`, 246 tests green, artifact
  `flowstate-ipa-36`, all 33 shots right).
- [x] Friendlier pages in 0.14.0 (build 18): food logged into each meal, plain wording and empty
  pages, lift session fixes, vibrations (commit `d1b4323`, run `46527539542`, 253 tests green,
  artifact `flowstate-ipa-38`, all 42 shots reviewed).
- [x] 0.14.0 (builds 19 to 21): Connect Apple Health on Today, simpler waiting words, every tab tap
  opens that tab's main page, plainer Trends, zone and Strain words, a Workouts/Lifts switch that
  text no longer runs under (commit `d8887b8`, run `46537733224`, 257 tests green, artifact
  `flowstate-ipa-41`, shots reviewed). Tab taps are unit-tested; on the phone they wait on its install.
- [x] 0.15.0 (builds 22 to 24): VoiceOver names for number fields and charts; add-food list that
  stays open with usual foods first, copying an earlier meal, the lift session's number bar, plates,
  rest strip and history (commit `47060a4`, run `46566779217`, 274 tests green, artifact
  `flowstate-ipa-43`, shots reviewed).
- [ ] On the phone: a lift session logged with the number bar, and a meal copied.
- [x] 0.16.0 (build 25): Today in one sentence, next, done and any earlier day; one day control;
  charts with the usual range; Trends groups and a year; colour roles; Apple's tab bar with the
  running session ([design.md](design.md)) (commit `34d95a6`, run `46570572810`, 303 tests green, artifact
  `flowstate-ipa-45`, shots reviewed).
- [x] 0.17.0 (build 26): Workouts by week with the last seven days, numbered zones, Body's heading,
  goal weight and folded measurements, How this works ([design.md](design.md#workouts)) (commit
  `3fe6574`, run `46603315874`, 311 tests green, artifact `flowstate-ipa-46`, shots reviewed).
- [x] 0.18.1 (build 28): text follows the phone's text size, rows stack at large sizes
  ([design.md](design.md)) (run `46613502586`, 313 tests green, artifact `flowstate-ipa-48`, shots
  reviewed at the normal and a large size).
- [x] 0.19.1 (build 31): reminders, reps left with warm-ups and rep ranges, sets per muscle and
  strength, learned calories, the cut check ([scores.md](scores.md), [lifts](architecture.md#lifts))
  (commit `5a18158`, run `46645648517`, 347 tests green, artifact `flowstate-ipa-51`, shots reviewed
  at the normal and a large size).
- [x] 0.20.0 (build 32): the usual meal, morning weight, copied day, dinner +, next set block, automatic
  backup, icon long press, Siri and Shortcuts ([design.md](design.md#one-tap)); `404b846`, run `46687449473` green, 368 tests,
  `flowstate-ipa-55`, shots reviewed at both text sizes.
- [x] 0.21.0 (build 33): meals as one sentence, recipes, the fridge, Siri's Log food
  ([architecture.md](architecture.md#food)); `3384c5e`, run `46751894753` green, 410 tests, `flowstate-ipa-60`,
  shots reviewed at both text sizes.
- [x] 0.22.0 (build 34): the weekly goal check-in, swap for today, exercise notes, waist to height
  ([scores.md](scores.md), [lifts](architecture.md#lifts)); `1f5d440`, run `46809330614` green, 432 tests,
  `flowstate-ipa-61`, shots reviewed.
- [x] 0.23.0 (build 35): a gentle way back on Today, the Face ID lock, the spreadsheet export
  ([design.md](design.md#settings)); `9564cff`, run `46912705202` green, 443 tests, `flowstate-ipa-63`,
  shots reviewed at both text sizes.
- [x] 0.24.0 (build 36): drop sets, supersets, 90 s rest for small lifts, a meal to fill in, USDA foods,
  label scan ([architecture.md](architecture.md#food)); `2c87c9e`, run `46975786096` green, 463 tests,
  `flowstate-ipa-69`, shots reviewed at both text sizes.
- [x] 0.25.0 (build 37): Energy v2 calories burned, treadmill sessions and lift calories
  ([scores.md](scores.md), [design.md](design.md#calories-burned)); `4a529f9`, run `47089929098` green,
  481 tests, `flowstate-ipa-74`, shots reviewed at both text sizes.
- [x] 0.26.0 (build 38): weights another app (a smart scale) wrote to Apple Health join the weigh-ins
  and every weight use ([architecture.md](architecture.md#body)); `aed2051`, run `47122627567` green,
  483 tests, `flowstate-ipa-75`, shots reviewed at both text sizes.
- [x] 0.27.0 (build 39): SF Pro titles, a running session full screen, Today's food line against the goal,
  Food's This week, treadmill rows in Workouts, short sessions, reminders that log, last week's review,
  rest mode and the Fitness page ([design.md](design.md)); `5198484`, run `47154757985` green, 497 tests,
  `flowstate-ipa-79`, shots reviewed at both text sizes.
- [x] 0.28.0 (build 40): the cocoa look and Today's score weeks; run 81, 502 tests, `flowstate-ipa-81`.
- [ ] On the phone: a meal reminder's Log it and a typed weight from the lock screen, a session hidden
  and reopened from the tab bar, and Fitness against Health's cardio fitness.
- [ ] On the phone: a smart scale's weigh-in shows in Weigh-ins with its app, and FlowState's own
  weigh-ins don't show twice.
- [ ] On the phone: a treadmill walk logged beside the Watch's Indoor Walk, a lift session's calories,
  and Food's calories so far against Apple's on a real day.
- [ ] On the phone: a label scan of a real European and US label, a drop set, a superset's rest, and the
  meal to fill in from Today's usual row.
- [ ] On the phone: the way-back card after a real break, the lock after a minute away and in the app
  switcher, and the zip opened in Numbers.
- [ ] On the phone: the check-in's Use and Undo, a swap mid-session and its Undo, a note, and the waist
  line with Health's height.
- [ ] On the phone: dictating a meal, and Siri's Log food with a known and an unknown food.
- [ ] On the phone: automatic backup's folder still works after a relaunch and a re-install; the icon's
  long press; each Siri phrase, and the usual meal from the Action button, under free signing.
- [ ] On the phone: a reminder's notification at 9:00, and its permission question.
- [x] Workouts in 0.6.0 (Train tab): this week's and earlier workouts with strain, each one's
  route line, stats, km splits, heart-rate zones and fastest 5 km; bests (5 km, longest run,
  runs this month) and pace at the same heart rate ([architecture.md](architecture.md#workouts))
  (commit `d201f7b`, run `46280699963`, 142 tests green, artifact `flowstate-ipa-15`).
- [ ] With the Watch: a real run's splits, zones and route match Apple's Fitness app.
- [ ] With the Watch: read `physicalEffort` and flights climbed against the 1.3 awake factor
  ([research/calories.md](research/calories.md)); read and add nothing until compared on real days.
- [x] Food page in 0.7.0, display only: the day's diary by meal with a day stepper, the goal ring
  and macros, the weekly calorie bank ([architecture.md](architecture.md#food)) with its row on
  Today's food card, protein left for dinner and the maintenance estimate (commit `8b195d5`,
  run `46286076132`, 152 tests green, artifact `flowstate-ipa-16`).
- [x] Add-food flows and the lift log in 0.8.0, from the flow mockups' defaults
  ([architecture.md](architecture.md#food), [lifts](architecture.md#lifts)) (commit `9f1b223`,
  run `46292090375`, 177 tests green, artifact `flowstate-ipa-18`).
- [ ] On the phone: a barcode scan and lookup, the rest alert with the screen locked, and a
  session saved to Health as a strength workout.
- [x] Body and Progress in 0.9.0, from the flow mockups' first options
  ([architecture.md](architecture.md#body)) (commit `3c73a58`, run `46295134200`, 189 tests green,
  artifact `flowstate-ipa-19`).
- [ ] On the phone: the camera's outline lines up, the timer, a photo saved without metadata and
  absent from the photo library, a weigh-in and its correction reaching Health.
- [x] Trends in 0.9.0, the accepted phase 3 page ([design.md](design.md#trends))
  (commit `6e3331a`, run `46296162786`, 193 tests green, artifact `flowstate-ipa-20`).

- [x] Settings in 0.10.0 ([design.md](design.md#settings)) (commit `91b2ede`, run
  `46343475193`, 215 tests green). Demo mode pushes it a second after launch, since a push set
  at launch left the shot on the launch screen; `settings.png` checked in run `46346254700`.
- [ ] On the phone: export a backup to Files and restore it into the app; the Health switches
  stop and resume writes.

## 5. Daily use

- [ ] Phone checks per feature, the seven-day refresh, restore from export, then WHOOP's slot is
  formally retired (its IPA stays cached).

## Open decisions

- None.
