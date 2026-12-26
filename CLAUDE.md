# FlowState

Akshat's personal iPhone fitness app, built natively in SwiftUI. Apple Watch data comes from
Apple Health (HealthKit). The app adds what Apple's own apps don't have: a food diary, a lift log,
body tracking and Progress, plus its own Recovery, Strain and Sleep scores computed from the Watch
data. No backend, account, telemetry or LLM calls.

**Status:** Personal shortcuts and local trend exports passed single-Mac CI. See setup.md for the candidate and todo.md for device checks.

## Files

- `architecture.md` — read before any design or code choice: the accepted decisions and why, and
  what the Watch records through HealthKit and how often.
- `code-map.md` — read before changing or adding code: which file owns each change, folder by
  folder in dependency order.
- `scores.md` — read before changing a score, calories burned, the cut check, the weekly bank, the
  goal check-in, waist to height or run pace: the accepted formulas with their sources.
- `design.md` — read before changing a screen: the current layout, Today, day control, charts,
  Workouts, Body, explanations, Trends and Settings.
- `features.md` — read before adding or changing a feature: accepted scope at launch and what
  is out.
- `lifts-and-body.md` — read before changing the lift log or Body: each screen's rules with their
  sources.
- `todo.md` — read before planning work: ordered phases, their gates and open decisions.
- `setup.md` — read before building, signing or installing: identity, toolchain, CI, sideload,
  WHOOP fallback.
- `ROADMAP.md` — the improvement loop's log: the batch in progress, the next iterations and ideas
  rejected; read before planning a batch.
- [Experience review](research/experience-review.md) — rationale, review scenarios and limits of the selected design.
- `research/enhancements.md` — read before proposing or planning a new feature: the ideas not built
  yet, ranked with evidence, signing limits and what not to build. Not accepted scope; an idea
  leaves when it is built or ruled out.
- `calories.md` — read before changing calories burned: the evidence and worked numbers behind
  Energy v2 (`scores.md` owns the formulas).
- `ui.md` — read before proposing or mocking a screen change for the design research.
- [mockups/](mockups/CLAUDE.md) — page mockups with synthetic data and switchable options, and which
  option was built; read before designing or mocking a screen.
- `README.md` — public overview.
- `project.yml` — XcodeGen spec: targets, bundle ID, version, Info.plist keys. CI generates the
  Xcode project from it; never commit a generated `.xcodeproj`.
- `FlowState/` — app source: `App/`, `Health/` (HealthKit reads, sync, write-back), `Scores/`
  (pure daily-input and score math), `Food/`, `Lifts/`, `Body/` (owned data and its rules),
  `Workouts/` (pure workout analysis), `Tags/` (night tags and their effects), `Store/` (SwiftData, backup, preferences), `Shortcuts/`
  (icon long press, Siri), `Features/` (design system and screens), `Assets.xcassets` (app icon), `Probe/` (diagnostic screen), `Widgets/` (what the
  widgets share); where each change goes is the [code map](code-map.md).
  `Support/*.entitlements` — capabilities applied by the CI ad-hoc signature (setup.md).
- `FlowStateWidget/` — the widget extension (Today widgets, the rest timer's Live Activity); CI
  adds it when packaging the IPA.
- `Tests/` — unit tests, run on the simulator in CI.
- `WidgetCheck/` — the widget signing probe, a separate app with a widget extension and its tests
  (todo.md 3.10); not in FlowState's scheme. `scripts/check-widget-check.py` checks its IPA.
- `scripts/check-app.py` — bundle and IPA check (identity, usage strings, exact entitlements, no
  profile; no extensions, or with `--widgets` exactly the widget); runs in CI.
- `scripts/install-flowstate.py` and `.cmd` — local Windows install and signing-expiry check using
  the existing Impactor profile; `scripts/test-install-flowstate.py` exercises the safety checks.
- `.github/workflows/ios.yml` — workflow checks and IPA packaging alongside the unit tests.
  The full suite uses iOS 26 simulators with four screenshot parts and builds both IPAs on Xcode 27. `.github/actions/prepare/`
  selects Xcode and generates the project for each job.
- `scripts/screenshots.sh` — the screenshot list and launcher, split between CI's parts (or `ONLY`
  named shots, for a quick check by hand).
- `scripts/check-screenshots.sh` — exercises launch recovery, text size and missing captures without Xcode.
- `scripts/check-docs.py`, run by `.github/workflows/docs.yml` on every push — fails on doc history,
  ticked TODO items, a long Status, an over-budget doc or a filled button with no text colour; warns near budget and on long Swift files.

## Code rules

- One job per file, folders by domain. A new file joins the [code map](code-map.md)
  in the same change.
- Dependencies point down only: screens and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Tags/`, `Scores/` →
  `Health/`, `Store/` → Foundation.
- HealthKit only in `Health/` and `Probe/`; WorkoutKit only there too (`Health/WatchRuns`, `Probe/`);
  WidgetKit and ActivityKit only in `Widgets/` and `FlowStateWidget/`. SwiftData only in `App/`, `Store/`, the `*Log.swift`
  files, `HealthSync` and `HealthWriteBack`. Models, `*Progress.swift` and `Scores/` import only
  Foundation and stay pure.
- Owned values are `StoredValue` structs saved through `RecordStore`; fields added later are
  optional. A value written to Health conforms to `HealthWritable` and joins the list in
  `HealthWriteBack.runOnce`.
- A `View` extension never returns `if … { modifier(…) } else { self }`: it doubles the page's type
  per call, and a long chain stalls launch until iOS kills the app (build 78). The check goes
  inside the modifier (`Features/Root/DemoPage.swift`; `ViewTypeSizeTests`).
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
  after a design is selected. Sage and the daily plan are defined in design.md.
- **Cloud builds:** there is no local Mac. Builds, tests and simulator screenshots run on GitHub
  Actions macOS. Every push passes the root GitHub privacy gate, and the repo carries no personal
  data, Apple team ID or local user paths.
- **Ask first** before adding a dependency or any network request beyond the barcode lookup.
- Index every new working file under `## Files` in the same edit, and update the owning doc with
  each material change.
