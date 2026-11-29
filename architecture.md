# Architecture

How FlowState is built and why. Accepted decisions are marked; open ones live in
[todo.md](todo.md#open-decisions).

## Platform

- **Native SwiftUI, iPhone only** (accepted). HealthKit, background delivery and Swift Charts are
  first-class in Swift; a Flutter bridge would sit between the app and its only data source.
- **No own Watch app at launch** (accepted). Free signing makes a Watch app unreliable to
  sideload: WHOOP had to strip its Watch companion because sideloaders don't rewrite its bundle-ID
  link. Apple's Workout app already records runs and walks.
- **Fresh repository** (accepted). WHOOP stays untouched as the fallback. A fork would mean
  deleting almost all of it (Flutter, WHOOP band Bluetooth stack), so there is nothing to reuse.

## Data ownership

| Data | Owner | Notes |
|---|---|---|
| Heart rate, HRV, resting HR, respiratory rate, wrist temperature, SpO2, VO2 max | Apple Health | Read only |
| Sleep stages | Apple Health | Read only; our Sleep score derives from them |
| Steps, distance, active/basal energy, exercise minutes | Apple Health | Read with statistics queries, which deduplicate iPhone and Watch |
| Workouts with routes (Apple Workout app) | Apple Health | Read only; we add our own analysis |
| Food diary, My foods, saved meals, goals | FlowState | Written to Apple Health as dietary energy and macros (accepted) |
| Body weight | FlowState | Written to Apple Health (accepted) |
| Measurements, progress photos | FlowState | Stay in the app |
| Lift log (sets, reps, load, rest) | FlowState | Optionally saved as a strength workout in Health (open) |
| Recovery, Strain, Sleep scores and their baselines | FlowState | Computed, versioned, recomputable from Health |

- **Scores are our own** (accepted). Apple shows raw measurements plus its own Readiness, Sleep
  Score, Training Load and Vitals, but none of those are exposed to apps
  ([research](research/healthkit-data.md#what-apple-keeps-to-itself)). Ours are computed from the raw
  data, each with its inputs visible.
- **Starts empty** (accepted). No WHOOP history, food or body data is imported.
- **Recompute, don't copy:** every score stores its algorithm version, so a formula change
  recomputes history from Health rather than editing old rows (the WHOOP `kAlgoVersion` lesson).

## Lessons carried from WHOOP

- An app container does not survive uninstall, and free signing makes reinstalling a real
  risk. FlowState needs a full encrypted export/restore to Files before its first daily-use
  install.
- Free signing expires every seven days. Keep a status/expiry warning and a cached known-good IPA.
- The personal IPA ships only the capabilities the signing profile grants: check the payload
  before every install.
- Background work is a bounded opportunity, not a promise. HealthKit background delivery wakes
  the app occasionally; the foreground refresh must always catch up on its own.

## Source layout

Set in phase 2. `FlowState/App/`, `FlowState/Health/` and `Tests/` exist from the phase 1
probe, with the probe's own screen in `FlowState/Probe/` until it is retired. Still to come:
`Scores/` (pure, testable formulas), `Store/` (food, lifts, body) and `Features/<screen>/`.
