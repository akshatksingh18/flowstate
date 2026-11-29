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
the Food page and weekly calorie bank, display only until the add-food flows are mocked (Lifts,
Body and Trends are placeholders). Build 1 is installed (Impactor, HealthKit granted). The
phase 1 gate waits on the Watch (todo.md).

## Files

- `architecture.md` — read before any design or code choice: the accepted decisions and why,
  including the score and maintenance formulas with their sources.
- `features.md` — read before adding or changing a feature: accepted scope at launch and what
  is out.
- `todo.md` — read before planning work: ordered phases, their gates and open decisions.
- `setup.md` — read before building, signing or installing: identity, toolchain, CI, sideload,
  WHOOP fallback.
- `research/healthkit-data.md` — read before score or data work: what the Watch records through
  HealthKit, how often, and the checks still open. Temporary; fold its conclusions into
  `architecture.md`.
- `mockups/phase3.html` — open in a browser to compare the phase 3 page mockups (synthetic data,
  switchable options); read before designing screens.
- `mockups/food-flows.html` — the add-food flow options (entry point, search, amount, new food,
  saved meals, goal, barcode consent) waiting on Akshat's pick; delete once built.
- `mockups/lift-flows.html` — the lift screens around the accepted session page (between
  sessions, set entry, rest timer, adding an exercise, split editor, finish and Health), waiting
  on Akshat's pick; delete once built.
- `README.md` — public overview.
- `project.yml` — XcodeGen spec: targets, bundle ID, version, Info.plist keys. CI generates the
  Xcode project from it; never commit a generated `.xcodeproj`.
- `FlowState/` — app source: `App/`, `Health/` (HealthKit reads, sync, write-back), `Scores/`
  (pure daily-input and score math), `Food/`, `Lifts/`, `Body/` (owned data and its rules),
  `Workouts/` (pure workout analysis), `Store/` (SwiftData, backup, preferences), `Features/`
  (design system and screens), `Probe/` (diagnostic screen); where each change goes is the
  [code map](architecture.md#code-map). `Support/FlowState.entitlements` — HealthKit
  capabilities, applied by the CI ad-hoc signature.
- `Tests/` — unit tests, run on the simulator in CI.
- `scripts/check-app.py` — bundle and IPA check (identity, usage strings, exact entitlements, no
  profile or extensions); runs in CI.
- `.github/workflows/ios.yml` — workflow lint, then macOS: generate, test, build, ad-hoc sign,
  package and upload the IPA.

## Code rules

- One job per file, folders by domain. A new file joins the [code map](architecture.md#code-map)
  in the same change.
- Dependencies point down only: screens → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Scores/` →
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
