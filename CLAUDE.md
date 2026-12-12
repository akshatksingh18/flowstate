# FlowState

Akshat's personal iPhone fitness app, built natively in SwiftUI. Apple Watch data comes from
Apple Health (HealthKit). The app adds what Apple's own apps don't have: a food diary, a lift log,
body tracking and Progress, plus its own Recovery, Strain and Sleep scores computed from the Watch
data. No backend, account, telemetry or LLM calls.

**Status:** Phase 4 features: everything in features.md is built and passes CI; build 16 is installed
(Impactor, HealthKit). The phase 1 gate waits on the Watch, phone checks on a newer install (todo.md).

## Files

- `architecture.md` — read before any design or code choice: the accepted decisions and why, and
  what the Watch records through HealthKit and how often.
- `scores.md` — read before changing a score, calories burned, the cut check, the weekly bank, the
  goal check-in, waist to height or run pace: the accepted formulas with their sources.
- `design.md` — read before changing a screen: the accepted look, Today, day control, charts,
  Workouts, Body, explanations, Trends and Settings.
- `features.md` — read before adding or changing a feature: accepted scope at launch and what
  is out.
- `todo.md` — read before planning work: ordered phases, their gates and open decisions.
- `setup.md` — read before building, signing or installing: identity, toolchain, CI, sideload,
  WHOOP fallback.
- `ROADMAP.md` — the improvement loop's log: the batch in progress, the next iterations and ideas
  rejected; read before planning a batch.
- `research/enhancements.md` — read before proposing or planning a new feature: the ideas not built
  yet, ranked with evidence, signing limits and what not to build. Not accepted scope; an idea
  leaves when it is built or ruled out.
- `calories.md` — read before changing calories burned: the evidence and worked numbers behind
  Energy v2 (`scores.md` owns the formulas).
- `ui.md` — read before proposing or mocking a screen change: the evidence that guides new screens
  and how the look was chosen (`design.md` owns the accepted look).
- `mockups/today.html` — the accepted look and Today's scores (option 4) among their mixes.
- `mockups/watch.html`, `mockups/polish.html` — built options; what was built is in features.md.
- `mockups/next.html`, `more.html`, `review.html` — D1–D10, E1–E5, F1–F6 options; what was built is
  in features.md, and D8 and F7 stay open in research/enhancements.md.
- `mockups/tags.html` — daily tags options; 1A, 2B and 3B were built (features.md).
- `mockups/extras.html` — tag companions and problem reports options; 4C and 6B were built (features.md).
- `mockups/round-g.html` — eating window, moods on Trends, tags against the next day; 1A, 2A and 3A were built (features.md).
- `mockups/whats-new.html` — a note on Today after an update; B, a row and a sheet, was built (features.md).
- `mockups/round-h.html` — mindful minutes and water options; 1B and 2A were built (features.md).
- `mockups/rhythm.html` — Apple Watch heart alerts on Recovery (B4) options; A was built (features.md).
- `mockups/phase3.html` — the phase 3 page mockups (synthetic data, switchable options); read
  before designing screens.
- `README.md` — public overview.
- `project.yml` — XcodeGen spec: targets, bundle ID, version, Info.plist keys. CI generates the
  Xcode project from it; never commit a generated `.xcodeproj`.
- `FlowState/` — app source: `App/`, `Health/` (HealthKit reads, sync, write-back), `Scores/`
  (pure daily-input and score math), `Food/`, `Lifts/`, `Body/` (owned data and its rules),
  `Workouts/` (pure workout analysis), `Tags/` (night tags and their effects), `Store/` (SwiftData, backup, preferences), `Shortcuts/`
  (icon long press, Siri), `Features/` (design system and screens), `Probe/` (diagnostic screen); where each change goes is the
  [code map](architecture.md#code-map). `Support/FlowState.entitlements` — HealthKit
  capabilities, applied by the CI ad-hoc signature.
- `Tests/` — unit tests, run on the simulator in CI.
- `WidgetCheck/` — the widget signing probe, a separate app with a widget extension and its tests
  (todo.md 3.10); not in FlowState's scheme. `scripts/check-widget-check.py` checks its IPA.
- `scripts/check-app.py` — bundle and IPA check (identity, usage strings, exact entitlements, no
  profile or extensions); runs in CI.
- `.github/workflows/ios.yml` — workflow lint and, in parallel on macOS, the unit tests, the IPA
  (build, ad-hoc sign, package) and demo-mode screenshots in three parts; `.github/actions/prepare/`
  selects Xcode and generates the project for each job.
- `scripts/screenshots.sh` — the screenshot list and launcher, split between CI's parts.
- `scripts/check-docs.py`, run by `.github/workflows/docs.yml` on every push — fails on doc history,
  ticked TODO items, a long Status or an over-budget doc; warns near budget and on long Swift files.

## Code rules

- One job per file, folders by domain. A new file joins the [code map](architecture.md#code-map)
  in the same change.
- Dependencies point down only: screens and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Tags/`, `Scores/` →
  `Health/`, `Store/` → Foundation.
- HealthKit only in `Health/` and `Probe/`; WorkoutKit only in `Probe/`. SwiftData only in `App/`, `Store/`, the `*Log.swift`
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
