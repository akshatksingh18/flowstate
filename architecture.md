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
- **XcodeGen in CI** (accepted): `project.yml` is the project; no `.xcodeproj` is committed.
- **iOS 26.0 minimum** (accepted), since CI builds with Xcode 26.6. RMSSD is computed from the
  Watch's beat-to-beat series rather than waiting for an Apple RMSSD type.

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
| Daily inputs (one digest per day of the Health values the scores use) | FlowState | Computed, versioned, recomputable from Health |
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

## Code map

Dependencies point down: screens → `Food/`, `Lifts/`, `Body/`, `Scores/` → `Health/`, `Store/` →
Foundation. In each domain, `*Models.swift` holds the values, `*Log.swift` the stored operations
and their rules, `*Progress.swift` the pure analysis. An area's tests are in
`Tests/<Area>Tests.swift`.

| To change | Go to (`FlowState/`) |
|---|---|
| Launch, the one container (built before any scene: background delivery can launch the app), foreground refresh | `App/FlowStateApp.swift` |
| Which Health types are read, written or observed | `Health/HealthCatalog.swift` |
| One day's raw Health values | `Health/HealthReader.swift` |
| Observers, anchors, which days recompute | `Health/HealthSync.swift`, `SyncState.swift` |
| What an owned value writes to Health, sync IDs, tombstones | `Health/HealthWritable.swift` |
| How and when writes reach Health | `Health/HealthWriteBack.swift` |
| Sleep nights, RMSSD, baselines, the daily digest | `Scores/`; score formulas join after Akshat's review |
| Schema versions and migrations | `Store/Schema.swift` |
| Saving and loading owned values; a new owned kind | `Store/RecordStore.swift` (a new kind is a `StoredValue` struct, no schema change) |
| Stored daily digests | `Store/SummaryStore.swift` |
| Export and restore, encryption | `Store/Backup.swift`, `BackupCrypto.swift` |
| Foods, diary entries, saved meals, goals, nutrient totals | `Food/FoodModels.swift`, `Nutrients.swift`, `FoodLog.swift` |
| Barcode lookup and its plausibility gates | `Food/OpenFoodFacts.swift` |
| Splits, workouts, sets | `Lifts/LiftModels.swift`, `LiftLog.swift` |
| Best set, trend, records, comparisons | `Lifts/LiftProgress.swift` |
| Weight, measurements, photos, goal phases | `Body/BodyModels.swift`, `BodyLog.swift` |
| Seven-day mean, week blocks, change, phase in force | `Body/BodyProgress.swift` |
| Photo re-encoding and metadata stripping | `Body/ProgressPhotoEncoder.swift` |
| The diagnostic screen | `Probe/`, until phase 3 screens replace it with `Features/<screen>/` |

## Sync and storage

- **SwiftData, local only** (accepted), a `VersionedSchema` with a migration plan. v2 holds the
  daily digests and one generic table of owned values (food, lifts, body, Health tombstones),
  each a JSON row keyed `<kind>/<uuid>`. A new kind or an optional field needs no migration; a
  renamed or removed field does.
- **Health write-back:** food entries (energy, protein, carbs, fat, fiber) and weigh-ins are
  written after every save, on unlock and when the app opens, only for types Akshat allowed.
  Each sample carries the sync ID `flowstate.<kind>.<uuid>.<field>` and the value's revision; an
  edit replaces the value's samples, a deletion leaves a tombstone until Health confirms the
  removal. Only FlowState's own samples are ever deleted. Lifts, measurements and photos stay
  in the app.
- **Barcode lookup** (Open Food Facts): off until Akshat allows it; sends only a check-digit-valid
  barcode, without cookies or cache. Implausible values are dropped (energy over 900 kcal or far
  from the macros' Atwater estimate, macros outside 0 to 100 g) and flagged products need a
  check before saving.
- **Progress photos** are re-encoded (longest side 2048 px), which strips location and camera
  metadata.
- **Sync:** every observed type has an observer query with background delivery (immediate for
  sleep, workouts, heartbeat series, HRV, resting HR, respiration, wrist temperature and SpO2;
  hourly for heart rate, steps, energy and exercise). A sync asks anchored queries what changed
  since a fixed start (35 days before the first sync), recomputes each affected day and saves
  the anchors only after those days are saved. A deletion recomputes the last 14 days. Opening
  the app or unlocking the phone always syncs today and yesterday; a locked phone waits.
- **A day** is the calendar day; it reads from noon the day before. Its main sleep is the longest
  session ending that day (asleep samples over 2 h apart split sessions), from Watch samples
  when the session has any, overlaps counted once; the rest are naps. Overnight values come only
  from inside the main sleep and stay empty without one.
- **RMSSD:** beat intervals outside 0.3 to 2.0 s, after a Watch gap, or over 20% from the previous
  interval are dropped; a series needs 20 differences; the night's value is the median series.
- **Backup file** (`FlowState-<date>.fsbackup`): `FSBK`, format byte, PBKDF2-HMAC-SHA256
  iterations (600,000) and a 16-byte salt, then AES-256-GCM with the header authenticated. A
  restore decrypts and decodes everything before replacing all rows in one transaction. Sync
  anchors are not backed up: after a restore the next sync recomputes. Format 2 carries the owned
  values; format 1 files still restore.
