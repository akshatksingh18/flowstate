# FlowState

Akshat's personal iPhone fitness app, built natively in SwiftUI. Apple Watch data comes from
Apple Health (HealthKit). The app adds what Apple's own apps don't have: a food diary, a lift log,
body tracking and Progress, plus its own Recovery, Strain and Sleep scores computed from the Watch
data. No backend, account, telemetry or LLM calls.

**Status:** Phase 4 features. 0.2.0 (build 2) added Health sync, per-day inputs and the
encrypted backup engine; 0.3.0 (build 3) the owned-data engines (food diary and barcode lookup,
lift log, body tracking, Health write-back); 0.4.0 (build 4) the accepted Recovery, Strain, Sleep
and maintenance formulas; 0.5.0 (build 5) the first screens in the accepted design (Today,
Recovery, Strain, Sleep, the dock); 0.6.0 (build 6) Workouts on the Train tab; 0.7.0 (build 7)
the Food page and weekly calorie bank; 0.8.0 (build 8) the add-food flows and the lift log;
0.9.0 (build 9) Body and Progress, and Trends; 0.10.0 (build 10) Settings, which opens
from Today's gear and holds the backup export and restore; 0.11.0 (build 11) Today's streaks,
records and milestones; 0.11.1 (build 12) page ends that scroll clear of the dock; 0.12.0 (build 13) Today's
calorie line; 0.12.1 (build 14) Sleep's stage timeline; 0.12.2
(build 15) room for the last date on charts; 0.13.0 (build 16) distance and energy units; 0.13.1 (build 17)
Diagnostics keeps the Health answers after a relaunch; 0.14.0 (build 18) food logged into each
meal, plainer wording, friendlier empty pages, vibrations; build 19 Connect Apple Health on Today,
simpler waiting words, tabs that open their main page; builds 20 and 21 plainer Trends, zone and Strain
words; build 22 a lighter first Health sync that resumes, and Apple's merged old workouts read right; build 23 VoiceOver names for number fields and charts; 0.15.0 (build 24) one-tap food adding, copied meals, the lift
session's number bar, plates and rest strip; 0.16.0 (build 25) Today in one sentence with any day
open, charts with your usual range, colour roles and Apple's tab bar; 0.17.0 (build 26) Workouts by
week, numbered zones, where weight is heading, and How this works on each page; 0.18.0 and 0.18.1 (builds 27 and 28) text that follows the
phone's text size; 0.19.0 and 0.19.1 (builds 29 to 31) backup and install reminders, reps left, warm-ups and rep ranges, sets per
muscle and strength, learned calories, and a check on a cut; 0.20.0 (build 32) one-tap meals, weight and
sets, automatic backup, the icon's long press and Siri; 0.21.0 (build 33) meals typed or said as one
sentence, recipes and the fridge; 0.22.0 (build 34) a weekly goal check-in, swapping an exercise for
today, exercise notes and waist to height; 0.23.0 (build 35) a gentle way back on Today, a Face ID
lock and a spreadsheet export. Build 16 is installed (Impactor, HealthKit
granted). The phase 1 gate waits on the Watch (todo.md).

## Files

- `architecture.md` — read before any design or code choice: the accepted decisions and why.
- `scores.md` — read before changing a score, calories burned, the cut check, the goal check-in or
  waist to height: the accepted formulas with their sources.
- `design.md` — read before changing a screen: the accepted look, Today, day control, charts,
  Workouts, Body, explanations, Trends and Settings.
- `features.md` — read before adding or changing a feature: accepted scope at launch and what
  is out.
- `todo.md` — read before planning work: ordered phases, their gates and open decisions.
- `setup.md` — read before building, signing or installing: identity, toolchain, CI, sideload,
  WHOOP fallback.
- `research/healthkit-data.md` — read before score or data work: what the Watch records through
  HealthKit, how often, and the checks still open. Temporary; fold its conclusions into
  `architecture.md`.
- `research/enhancements.md` — read before proposing or planning a new feature: ranked ideas with
  evidence, signing limits and what not to build. Not accepted scope.
- `research/ui.md` — read before proposing or mocking a screen change: how other apps
  do it, what guides new screens. Not accepted scope.
- `mockups/phase3.html` — open in a browser to compare the phase 3 page mockups (synthetic data,
  switchable options); read before designing screens.
- `mockups/lifts-food-entry.html` — open in a browser to pick the options for enhancements 4 and 5
  and the fill-in usual meal; delete once they are built.
- `README.md` — public overview.
- `project.yml` — XcodeGen spec: targets, bundle ID, version, Info.plist keys. CI generates the
  Xcode project from it; never commit a generated `.xcodeproj`.
- `FlowState/` — app source: `App/`, `Health/` (HealthKit reads, sync, write-back), `Scores/`
  (pure daily-input and score math), `Food/`, `Lifts/`, `Body/` (owned data and its rules),
  `Workouts/` (pure workout analysis), `Store/` (SwiftData, backup, preferences), `Shortcuts/`
  (icon long press, Siri), `Features/` (design system and screens), `Probe/` (diagnostic screen); where each change goes is the
  [code map](architecture.md#code-map). `Support/FlowState.entitlements` — HealthKit
  capabilities, applied by the CI ad-hoc signature.
- `Tests/` — unit tests, run on the simulator in CI.
- `scripts/check-app.py` — bundle and IPA check (identity, usage strings, exact entitlements, no
  profile or extensions); runs in CI.
- `.github/workflows/ios.yml` — workflow lint, then macOS: generate, test, demo-mode
  screenshots, build, ad-hoc sign, package and upload the IPA and screenshots.

## Code rules

- One job per file, folders by domain. A new file joins the [code map](architecture.md#code-map)
  in the same change.
- Dependencies point down only: screens and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Scores/` →
  `Health/`, `Store/` → Foundation.
- HealthKit only in `Health/` and `Probe/`. SwiftData only in `App/`, `Store/`, the `*Log.swift`
  files, `HealthSync` and `HealthWriteBack`. Models, `*Progress.swift` and `Scores/` import only
  Foundation and stay pure.
- Owned values are `StoredValue` structs saved through `RecordStore`; fields added later are
  optional. A value written to Health conforms to `HealthWritable` and joins the list in
  `HealthWriteBack.runOnce`.
- Missing data stays `nil`; no force unwraps outside tests; errors are thrown or shown, never
  dropped.
- Every change ships with tests in `Tests/<Area>Tests.swift` (`TestCalendar`, in-memory
  container). Comments describe current behaviour only.

## Working agreement

- **Reference, not a fork:** the paused WHOOP app (`../whoop/build/worktrees/build95-repairs/`)
  is a reference for formulas, food/lift/body flows and the CI/sideload pipeline
  (`metrics-map.md`, `rules.md`, `setup.md`, `guides/IOS_SIDELOAD.md`,
  `.github/workflows/personal-ios.yml`). Copy ideas, not Flutter code. Never change WHOOP from
  here: it is the fallback if the Watch goes back.
- **WHOOP facts are leads, not truth:** before any WHOOP formula, constant or claim is
  implemented, check it against published research or Apple's documentation on the web, cite
  the source in the owning doc, and replace or flag what doesn't hold.
- **Apple Health is the source** for Watch measurements. Read them, never copy them into our own
  store as truth. The app stores only what it owns (food, lifts, body, its computed scores).
- **Honest numbers:** missing data stays missing, estimates are labelled, and every score shows
  its inputs. No score is shown without enough data.
- **Mockups before UI:** show full pages with synthetic data and switchable options, build only
  after Akshat picks. The accepted design borrows WHOOP's panels and family colours; nothing
  else in WHOOP's `DESIGN.md` binds FlowState.
- **Cloud builds:** there is no local Mac. Builds, tests and simulator screenshots run on GitHub
  Actions macOS. Every push passes the root GitHub privacy gate, and the repo carries no personal
  data, Apple team ID or local user paths.
- **Ask first** before adding a dependency or any network request beyond the barcode lookup.
- Index every new working file under `## Files` in the same edit, and update the owning doc with
  each material change.
