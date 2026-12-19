# Architecture

How FlowState is built and why. Accepted decisions are marked; open ones live in
[todo.md](todo.md#open-decisions).

## Platform

- **Native SwiftUI, iPhone only** (accepted). HealthKit, background delivery and Swift Charts are
  first-class in Swift; Flutter needs a bridge.
- **No own Watch app at launch** (accepted). Sideloaders break a Watch companion's
  bundle-ID link, and Apple's Workout app already records runs.
- **Fresh repository** (accepted). WHOOP stays the untouched fallback.
- **iOS 26.0 minimum** (accepted); iOS 27 APIs sit behind `#available`.

## Data ownership

| Data | Owner | Notes |
|---|---|---|
| Heart rate, HRV, resting HR, respiratory rate, wrist temperature, SpO2, VO2 max | Apple Health | Read only |
| Apple's overnight RMSSD (iOS 27) | Apple Health | Read into the digest, not observed; beside ours on Diagnostics, in no score |
| Sleep stages | Apple Health | Read only (`sleepAnalysis`: core, deep, REM, awake); our Sleep score derives from them |
| Steps, distance, active/basal energy, exercise minutes | Apple Health | Read with statistics queries, which deduplicate iPhone and Watch; summing raw samples would double count |
| Workouts with routes (Apple Workout app) | Apple Health | Read only; we add our own analysis |
| Food diary, My foods, saved meals, goals | FlowState | Written to Apple Health as energy, macros and caffeine (accepted) |
| Body weight | FlowState | Written to Apple Health (accepted) |
| Other apps' weights (smart scale) | Apple Health | Read; copied beside weigh-ins, not backed up |
| Other apps' body fat (smart scale) and blood pressure (cuff) | Apple Health | Read live on Body; never stored |
| Measurements, progress photos, treadmill sessions | FlowState | Stay in the app |
| Night tags (tapped, drinks, dropped automatic tags) | FlowState | Stay in the app; in the backup and spreadsheet, never written to Health |
| Problem reports (crashes and freezes from MetricKit) | Apple, on the phone | Files in Application Support, newest 20 in 90 days; not in the backup or spreadsheet; leave only when shared |
| Lift log (sets, reps, load, rest) | FlowState | Optionally a strength workout in Health (accepted, [Lifts](lifts-and-body.md#lifts)) |
| Daily inputs (a digest per day of the values the scores use) | FlowState | Computed, versioned, recomputable from Health |
| Recovery, Strain, Sleep scores and calories burned | FlowState | Computed on the fly from the stored digests ([Scores](#scores)) |
| Date of birth, biological sex, height | Apple Health | Read only, for Strain, Sleep need, BMR, waist to height |
| State of Mind (moods you log) | Apple Health | Read into the daily digest for the Mood row and Low mood tag; never written |
| Mindful sessions (any app) | Apple Health | Read into the daily digest as minutes, overlaps once, for Mindful; never written |
| Water added on Food | FlowState | Written to Apple Health as water under Food's switch; other apps' water read when Food opens |

- **Scores are our own** (accepted). Apple's Readiness (Series 12 and Ultra 4,
  [Tom's Guide](https://www.tomsguide.com/wellness/smartwatches/apple-watch-series-12),
  [Sahha](https://sahha.ai/blog/apple-event-2026-health-readiness-labs/)), Sleep Score, Training
  Load, Vitals and Health Age aren't exposed to apps; Apple keeps them to itself, so FlowState
  computes its own (Sleep Score: an Apple engineer, [forum thread](https://developer.apple.com/forums/thread/800403)).
- **What the Watch records:** heart rate every few minutes at rest (more often on a Series 12, by
  [Apple's account](https://apple.com/newsroom/2026/09/introducing-apple-watch-series-12-with-the-all-new-health-sensing-system/))
  and about every second in workouts.
  HRV comes only as SDNN, a different measure from WHOOP's RMSSD, so RMSSD is computed from the
  beat-to-beat series (`HKHeartbeatSeriesSample`).
  Resting heart rate and walking heart rate come once a day from Apple, breathing disturbances once a
  night (Apple doesn't publish its elevated threshold).
  Respiratory rate, wrist temperature and SpO2 are overnight values; VO2 max and one-minute
  heart-rate recovery are occasional values.
  Apple's Workout app records workouts with their routes and altitude, and Apple's effort score is
  related to its workout.
  Each type read or written is in `Health/HealthCatalog.swift`; for write back we need write
  permission per type.
- **Starts empty** (accepted). No WHOOP history, meals or body data is imported; only WHOOP's saved
  foods, from its database export when Akshat asks (Settings, Import foods from WHOOP).
- **Recompute, don't copy:** every score stores its algorithm version; a formula change
  recomputes history from Health.

## Code map

Where each change goes, folder by folder in dependency order, is in [code-map.md](code-map.md).

## Sync and storage

- **SwiftData, local only** (accepted), a `VersionedSchema` with a migration plan. v3 holds the
  daily digests, other apps' weights from Health and one generic table of owned values (food,
  lifts, body, Health tombstones), each a JSON row keyed `<kind>/<uuid>`. A new kind or an optional field needs no migration; a
  renamed or removed field does.
- **Health write-back:** food (energy, macros, fiber, caffeine) and weigh-ins are written after
  each save, on unlock and at opening, only for allowed types. Each sample carries the sync ID
  `flowstate.<kind>.<uuid>.<field>` and the revision; an edit replaces the samples, a deletion leaves a
  tombstone until Health confirms it. Only FlowState's own samples are deleted. A lift session reaches
  Health only as a strength workout (`HKWorkoutBuilder`); deleting the session leaves it there. Settings
  can turn food and weight writes off: Health keeps what it holds, deletions follow, and on again catches up.
- **Barcode lookup** (Open Food Facts): off until allowed at the first scan (Not now opens the new-food
  form and asks next time), then a switch in the add-food list or Settings. It sends only a
  check-digit-valid barcode, without cookies or cache. Implausible values are dropped (over 900 kcal or
  far from the Atwater estimate, macros outside 0 to 100 g); flagged products need a check.
- **Progress photos:** FlowState's own camera, re-encoded (longest side 2048 px) without location or
  camera metadata, never into the photo library.
- **Sync:** every observed type has an observer query with background delivery (immediate for
  sparse types, hourly for frequent ones). A sync asks anchored queries
  what changed since a fixed start (35 days before the first sync), keeps the changed days, then
  moves the anchors; days recompute newest first and an interrupted sync carries on. A deletion recomputes the last 14 days; a restore or a new Health
  answer reads all again. Opening the app or unlocking the phone always syncs today and
  yesterday; a locked phone waits.
- **Merged samples:** Health [condenses](https://developer.apple.com/documentation/healthkit/accessing-condensed-workout-samples)
  workouts a few months old; heart rate and distance read each entry.
- **A day** is the calendar day; it reads from the clock's noon the day before. Its main sleep is the longest
  session ending that day in the zone Health recorded it in, else the phone's, so a flight never
  moves a night (asleep samples over 2 h apart split sessions), from Watch samples
  when the session has any, overlaps counted once; the rest are naps. Overnight values come only
  from inside the main sleep and stay empty without one.
- **RMSSD:** beat intervals outside 0.3 to 2.0 s, after a Watch gap, or over 20% from the previous
  interval are dropped; a series needs 20 differences; the night's value is the median series.
- **Backup file** (`FlowState-<date>.fsbackup`): `FSBK`, format byte, PBKDF2-HMAC-SHA256
  iterations (600,000) and a 16-byte salt, then AES-256-GCM with the header authenticated. A
  restore decodes everything before replacing all rows in one transaction; sync anchors stay out.
  Format 2 carries the owned values; format 1 still restores. Settings exports to Files (password
  typed twice, 8+ characters) and restores after a warning; the last export's date lives outside the
  store. The spreadsheet export (5 CSV files in a zip, deleted when its sheet closes) is not encrypted
  and never restores. A restore drill (`BackupRestoreTests`) restores a full demo store and compares
  every owned kind field by field on each CI run.
- **Automatic backup** (off until turned on in Settings): a Files folder and a password once; the app then
  writes the same encrypted file there when opened, at most daily and only after a change, and deletes its
  own past the newest 5. The password stays in this phone's Keychain. A folder in iCloud Drive leaves the
  phone, encrypted: Akshat's choice. A failure shows in Settings and on Today and is tried at every opening.
- **Shortcuts** are App Intents inside the app, no extension, using `ScreenData` and `HealthSync` like a
  screen, even under the Face ID lock.

## Scores

Formulas and their sources, run pace included: [scores.md](scores.md).

## Workouts

- Workouts are Apple's (the Workout app's records in Health); pages read samples when they open
  and store nothing. Strain per workout comes from the Strain score.
- Splits: cumulative distance samples interpolated at each km or mile; a last part under
  50 m is dropped. Best efforts are the fastest stretch of the distance over any start.
- Heart-rate zones are shares of heart-rate reserve (Karvonen) on the Strain anchors: Z1 below
  60%, then 70, 80 and 90%. Each sample counts until the next, at most 30 s (or its own length).
- The route is a drawn line: map tiles would be a network request.

## Food

- The weekly bank and its kg: [scores.md](scores.md#the-weekly-calorie-bank).
- Protein left for dinner appears on today while dinner is empty: the saved meals that fit the
  calories left, nearest the protein gap, at most two.
- **Adding food**: every way in opens one list (its look: [design.md](design.md#food)). Foods in that
  meal on 2 of the last 14 days come first; a meal's + opens it for that meal, else the time of day
  picks. New foods need a name and calories, and blank nutrients stay unknown. Nutrition entered
  for a serving is normalized to the existing base amount (100 g, 100 ml or 1 piece). The actual
  portion scales that value. A logged entry keeps its own amount, nutrient snapshot and chosen
  unit. A new goal starts
  today, its 4/4/9 macro energy checked against its calories.
- **A meal to fill in** (the usual meal's row; the add-food list, not snacks): foods had at that meal on
  2 of the last 14 days, plus added, less removed (12 at most), each an empty box in its own unit with
  last time's amount to tap in; Same as last time fills all. One button logs, with Undo.
- **USDA foods**: 321 generic foods per 100 g from FoodData Central's Foundation Foods (April 2026,
  CC0), bundled, so a search sends nothing; foods without energy are left out. Logging one, marked
  USDA, copies it into My foods. If the file is missing or unreadable, the search says so.
- **Label scan**: VisionKit's live text, on the phone, reads energy, protein, carbs, fat and fibre per
  100 g, else per serving scaled by its printed weight, else per serving, into the new-food form to check.
- **A meal as one sentence** ("2 eggs, 80 g oats, toast"): the search field, or Siri's Log food, reads it
  on the phone with plain code against your own foods and saved meals. An amount left out is last
  time's, else one serving, and says so. A word finds the whole name first, then a food logged lately, then the shortest name; a saved meal only when no food
  fits. One that finds nothing stays a question and blocks logging. A food picked for a word is
  remembered (`FoodWord`). "for breakfast" names the meal.
- **Recipes**: ingredients keep their nutrients from when they were added; a nutrient missing from one
  stays unknown for the dish. Weighed with the pot it is a food per 100 g, else per portion. Cooking
  again keeps ingredients and the pot's weight. Portions logged before an edit keep their numbers.

What the lift log and the Body page do, rest rules and their sources included:
[lifts-and-body.md](lifts-and-body.md).
