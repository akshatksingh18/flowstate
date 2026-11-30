# Architecture

How FlowState is built and why. Accepted decisions are marked; open ones live in
[todo.md](todo.md#open-decisions).

## Platform

- **Native SwiftUI, iPhone only** (accepted). HealthKit, background delivery and Swift Charts are
  first-class in Swift; a Flutter bridge would sit between the app and its only data source.
- **No own Watch app at launch** (accepted). Sideloaders don't rewrite a Watch companion's
  bundle-ID link (WHOOP had to strip its own), and Apple's Workout app already records runs.
- **Fresh repository** (accepted). WHOOP stays untouched as the fallback; a fork would delete
  almost all of it (Flutter, the band's Bluetooth stack).
- **XcodeGen in CI** (accepted): `project.yml` is the project; no `.xcodeproj` is committed.
- **iOS 26.0 minimum** (accepted), since CI builds with Xcode 26.6. RMSSD is computed from the
  Watch's beat-to-beat series rather than waiting for an Apple RMSSD type.

## Design

Accepted by Akshat from the phase 3 mockups (the "Accepted" look in
[mockups/phase3.html](mockups/phase3.html), which holds the exact values).

- **Jewel black palette:** pure black ground for the OLED screen, near-black panels, near-white
  text. One colour per family: Recovery emerald, Strain coral, Sleep periwinkle. The Recovery
  score itself is green, yellow or red by band. Every text colour clears 4.5:1 on its panel.
- **Panels:** WHOOP's idea: 26 pt continuous corners, a hairline edge and a faint top light.
- **Colour mesh background:** soft emerald and periwinkle washes, Akshat's pick and the one
  exception to the no-gradient rule; everything else is flat.
- **Today, stacked:** Recovery, Strain and Sleep rings first, then Watch tiles, food, workouts,
  streak bars (food days, bedtime within 30 min of usual, lift sessions against the split), the
  calorie line and milestone rings (longest run, lift record, nights tracked, 100 km run-and-walk
  month, green week, runs this month). Scores are rings everywhere.
- **Type:** SF Pro for text; SF Mono with tabular figures for numbers and page titles.
- **Floating dock tab bar:** Today · Train (a Workouts/Lifts switch) · Food · Body · Trends.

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
| Lift log (sets, reps, load, rest) | FlowState | A finished session goes to Health as a strength workout when the finish switch is on (accepted) |
| Daily inputs (one digest per day of the Health values the scores use) | FlowState | Computed, versioned, recomputable from Health |
| Recovery, Strain, Sleep scores and maintenance estimate | FlowState | Computed on the fly from the stored digests ([Scores](#scores)) |
| Date of birth, biological sex, height | Apple Health | Read only, for Strain, Sleep need and BMR |

- **Scores are our own** (accepted). Apple's Readiness, Sleep Score, Training Load and Vitals
  aren't exposed to apps
  ([research](research/healthkit-data.md#what-apple-keeps-to-itself)). Ours are computed from the raw
  data, each with its inputs visible.
- **Starts empty** (accepted). No WHOOP history, food or body data is imported.
- **Recompute, don't copy:** every score stores its algorithm version, so a formula change
  recomputes history from Health rather than editing old rows (the WHOOP `kAlgoVersion` lesson).

## Lessons carried from WHOOP

- A container doesn't survive uninstall and free signing makes reinstalls likely: the encrypted
  Files export comes before daily use, with an expiry warning and a cached known-good IPA.
- Ship only the capabilities the signing profile grants; check the payload before every install.
- Background delivery is bounded: the foreground refresh always catches up alone.

## Code map

Dependencies point down: screens (`Features/`) → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Scores/` → `Health/`, `Store/` →
Foundation. In each domain, `*Models.swift` holds the values, `*Log.swift` the stored operations
and their rules, `*Progress.swift` the pure analysis. An area's tests are in
`Tests/<Area>Tests.swift`.

| To change | Go to (`FlowState/`) |
|---|---|
| Launch, the one container (built before any scene: background delivery can launch the app), foreground refresh | `App/FlowStateApp.swift` |
| Debug-only demo launch for CI screenshots: synthetic data, no HealthKit | `App/DemoData.swift`, `Features/Root/DemoPage.swift` |
| Which Health types are read, written or observed | `Health/HealthCatalog.swift` |
| One day's raw Health values | `Health/HealthReader.swift` |
| Observers, anchors, which days recompute | `Health/HealthSync.swift`, `SyncState.swift` |
| What an owned value writes to Health, sync IDs, tombstones | `Health/HealthWritable.swift` |
| How and when writes reach Health | `Health/HealthWriteBack.swift` |
| Sleep nights, RMSSD, waking heart-rate minutes, the daily digest | `Scores/SleepNights.swift`, `HeartRateVariability.swift`, `HeartRateMinutes.swift`, `DailyInputs.swift` |
| Baselines, the score history, age/sex/height | `Scores/Baseline.swift`, `Statistics.swift`, `ScoreHistory.swift`, `ScoreOutcome.swift`, `Profile.swift` |
| Recovery, Strain, Sleep, maintenance calories | `Scores/Recovery.swift`, `Strain.swift`, `SleepScore.swift`, `Maintenance.swift` (digestion: `Food/Nutrients.swift`) |
| Schema versions and migrations | `Store/Schema.swift` |
| Saving and loading owned values; a new owned kind | `Store/RecordStore.swift` (a new kind is a `StoredValue` struct, no schema change) |
| Stored daily digests | `Store/SummaryStore.swift` |
| Export and restore, encryption | `Store/Backup.swift`, `BackupCrypto.swift` |
| Foods, diary entries, saved meals, goals, nutrient totals | `Food/FoodModels.swift`, `Nutrients.swift`, `FoodLog.swift` |
| Food form numbers, blank-means-unknown nutrients, the macro check; what the add-food search offers | `Food/FoodForm.swift`, `FoodPicker.swift` |
| Barcode lookup and its plausibility gates | `Food/OpenFoodFacts.swift` |
| The weekly calorie bank | `Food/CalorieBank.swift` |
| Splits, workouts, sets | `Lifts/LiftModels.swift`, `LiftLog.swift` |
| Best set, trend, records, comparisons | `Lifts/LiftProgress.swift` |
| The split's rotation, session length, planned sets and rest, the next set's suggestion, the week's count | `Lifts/LiftPlan.swift` |
| Saving a lift session to Health as a strength workout | `Health/LiftHealthWriter.swift` |
| Weight, measurements, photos, goal phases | `Body/BodyModels.swift`, `BodyLog.swift` |
| Seven-day mean, week blocks, change, phase in force; the 4-week trend, the goal's target line, the scale against the food log, the weigh-in list, photo sets | `Body/BodyProgress.swift` |
| Photo re-encoding and metadata stripping | `Body/ProgressPhotoEncoder.swift` |
| Splits, best efforts, heart-rate zones, pace at the same heart rate | `Workouts/WorkoutModels.swift`, `WorkoutProgress.swift` |
| One workout's distance, heart-rate and route samples, read when its page opens | `Health/WorkoutDetailReader.swift` |
| Owned data the screens read (preferences, a day's food diary and the week's bank, the weight, body tracking with the food log's prediction, Trends' inputs); the week's first day, sleep target, bank spread, units, the Health write switches; export and restore from Settings | `App/ScreenData.swift`, `Store/Preferences.swift`, `Store/Units.swift` |
| Colours, type, panels, rings, meters, charts, number and time wording | `Features/Design/` (`Theme`, `Tone`, `Panel`, `Ring`, `Charts`, `Format`) |
| Tabs and the floating dock | `Features/Root/` |
| A screen: its pure model (what it shows, testable) and its view | `Features/<Screen>/<Screen>Model.swift`, `<Screen>View.swift` (Today, with `StreaksModel` and `FuelLine`, Recovery, Strain, Sleep with `SleepTimeline`, Food, Body, Trends; Train holds the Workouts/Lifts switch, `TrainView`, and Workouts with its detail page) |
| The add-food sheets: search, amount, new food, goal, saved meal, a meal's items, the barcode camera | `Features/Food/` (`FoodAddView`, `FoodAmountView`, `FoodEditorView`, `GoalEditorView`, `SavedMealLogView`, `FoodEntriesView`, `BarcodeScanView`) |
| The lift screens: between sessions, the session, adding an exercise, the split, the finish summary; their wording; the rest alert | `Features/Lifts/` (`LiftsView`, `LiftSessionView`, `AddExerciseView`, `SplitEditorView`, `SplitWorkoutView`, `LiftSummaryView`, `LiftText`, `RestAlerts`) |
| The Body sheets and pages: weigh-in, the weigh-in list, tape, the body goal, the progress camera and its capture session, comparing photos, photo thumbnails | `Features/Body/` (`WeighInView`, `WeighInsView`, `MeasurementsView`, `BodyGoalView`, `ProgressCameraView`, `PhotoCamera`, `PhotoCompareView`, `PhotoThumbnail`) |
| Settings: its wording and the page | `Features/Settings/` (`SettingsModel`, `SettingsView`) |
| The diagnostic screen | `Probe/` |

## Sync and storage

- **SwiftData, local only** (accepted), a `VersionedSchema` with a migration plan. v2 holds the
  daily digests and one generic table of owned values (food, lifts, body, Health tombstones),
  each a JSON row keyed `<kind>/<uuid>`. A new kind or an optional field needs no migration; a
  renamed or removed field does.
- **Health write-back:** food entries (energy, protein, carbs, fat, fiber) and weigh-ins are
  written after every save, on unlock and when the app opens, only for types Akshat allowed.
  Each sample carries the sync ID `flowstate.<kind>.<uuid>.<field>` and the value's revision; an
  edit replaces the value's samples, a deletion leaves a tombstone until Health confirms the
  removal. Only FlowState's own samples are ever deleted. A lift session reaches Health only as
  a strength workout (start and end, via `HKWorkoutBuilder`); its sets stay in the app, and
  deleting the session leaves that workout in Health. Settings can turn the food and weight writes
  off (on by default): Health keeps what it holds, deletions still follow, and turning one back
  on catches up.
- **Barcode lookup** (Open Food Facts): off until Akshat allows it, asked at the first scan
  ("Not now" opens the new-food form and asks again next scan); once answered, a switch at the
  foot of the add-food list or in Settings changes it. It sends only a check-digit-valid
  barcode, without cookies or cache. Implausible values are dropped (energy over 900 kcal or far
  from the macros' Atwater estimate, macros outside 0 to 100 g) and flagged products need a
  check before saving.
- **Progress photos** are taken with FlowState's own camera and re-encoded (longest side
  2048 px), which strips location and camera metadata; they never reach the photo library.
- **Sync:** every observed type has an observer query with background delivery (immediate for
  sleep, workouts, heartbeat series, HRV, resting HR, respiration, wrist temperature and SpO2;
  hourly for heart rate, steps, distance, energy and exercise). A sync asks anchored queries
  what changed since a fixed start (35 days before the first sync), reads the Health profile,
  recomputes each affected day, and only then saves the anchors. A deletion recomputes the last
  14 days. Opening the app or unlocking the phone always syncs today and yesterday; a locked
  phone waits.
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
  values; format 1 files still restore. Settings exports to Files (password typed twice, 8+
  characters) and restores a picked file after a replace-everything warning; the last export's
  date lives outside the store, so a restore never rewinds it.

## Scores

Accepted formulas, coded in `Scores/`. Each WHOOP rule was checked against published sources
first; "FlowState's own" marks a rule with no published source, kept for the reason given and
labelled on screen.

**Shared rules**

- Scores read only stored `DailyInputs` (v2 adds walking/running distance and per-minute waking
  heart rate) and the Health profile (date of birth, biological sex, latest height). Each
  carries a `version` and returns a value or what it waits for ("HRV nights: 9 of 14").
- A baseline uses prior days only: median and MAD × 1.4826, falling back to mean and sample SD
  when MAD is 0. Missing inputs drop out; nothing is filled in.

**Recovery (0–100)**, from the main sleep that ended on the day.

- Inputs and weights (FlowState's own; a [2025 review](https://doi.org/10.1515/teb-2025-0001)
  found no composite wearable score validated): ln RMSSD 0.35, sleeping HR 0.25 (lower is
  better), minutes asleep 0.20 (adds at most +1 z, since sleep and HRV overlap), respiratory
  rate 0.12 and wrist temperature 0.08, which count only when they rise, as in illness studies
  ([challenge cohort](https://pmc.ncbi.nlm.nih.gov/articles/PMC8482058)).
- Robust z per input against up to 60 prior nights, usable from 14 (HRV practice uses 40–60
  days: [AIS guide](https://www.ais.gov.au/__data/assets/pdf_file/0013/1130260/HRV-BPG_FINAL.pdf),
  [Plews 2013](https://doi.org/10.1007/s40279-013-0071-8)). z = Σ w·z / Σ w over inputs present;
  score = 100 / (1 + e^−z), display only, so 50 is a usual night.
- Bands: yellow is within ±0.5 z (scores 38–62), green above, red below; WHOOP's 67/34 have no
  source, and smaller changes sit inside the smallest worthwhile change
  ([Buchheit 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC3936188)).
- Gates: HRV from at least 2 heartbeat series in the main sleep, 14 HRV nights, at least 2
  inputs and weight 0.5. The screen ranks each input's contribution and shows the 7-night
  geometric mean RMSSD beside the score.

**Strain (0–21)**, FlowState's index, not WHOOP's number.

- Waking heart-rate minutes: each Watch sample outside sleep and naps covers the time to the
  next, at most 10 min; a minute counts once 30 s are covered.
- x = (HR − RHR) / (HRmax − RHR), clamped 0–1. RHR is the median sleeping HR of the prior 60
  nights (14 minimum); HRmax is the higher of 208 − 0.7·age
  ([Tanaka 2001](https://doi.org/10.1016/S0735-1097(00)01054-8)) and the highest workout HR over
  today and the prior 180 days.
- Banister load f(x) = x·k·e^(b·x), men k 0.64, b 1.92, women 0.86, 1.67
  ([Morton 1990](https://doi.org/10.1152/jappl.1990.69.3.1171)); its weighting retests poorly
  ([review](https://export.arxiv.org/pdf/2503.14841)), hence "index".
- Net load = Σ max(0, f(x) − f(q)), q the median of the prior 30 days' median waking x (7 days
  with 60 minutes needed), capped at 0.40: the flex-HR idea that light activity barely moves
  heart rate ([Ceesay 1989](https://www.cambridge.org/core/product/identifier/S0007114589000267/type/journal_article)); the cap is FlowState's own.
- Strain = 21·ln(1 + 14u) / ln 15, u = min(1, net / 400): FlowState's display calibration, which
  puts WHOOP's anchors (60 min walk, 45 min run, 90 min hard) near 3, 9 and 17. A workout's
  strain uses the same map on its own minutes; net loads add, strains don't. A day needs 60
  measured waking minutes, and the screen shows the count.

**Sleep (0–100)**, Apple's 50/30/20 split ([Apple](https://support.apple.com/guide/watch/apded441a669)).

- Duration 50 × asleep ÷ need. Need = target (8 h default,
  [Watson 2015](https://doi.org/10.5665/sleep.4716)) + ¼ × debt over the prior 7 nights − the
  previous day's naps; repaying slowly matches recovery-sleep studies
  ([Kitamura 2016](https://doi.org/10.1038/srep35812)). Clamped to the National Sleep
  Foundation's "may be appropriate" hours: 6–11 under 26, 6–10 to 64, 5–9 from 65, 6–10 when age
  is unknown ([Hirshkowitz 2015](https://pubmed.ncbi.nlm.nih.gov/29073412/),
  [NSF](https://www.eurekalert.org/news-releases/554948)).
- Consistency 30: full within 15 min of the median onset of the prior 13 nights, none from 150
  min; needs 5 nights, until then the score is the other parts out of 70.
- Interruptions 20: full at 10 min awake or less, none from 70 min. Stages are shown, not
  scored. Needs a Watch main sleep.

**Maintenance (kcal/day)**, a labelled formula estimate; the calorie goal never moves.

- BMR (Mifflin–St Jeor, closest to measured in adults:
  [Frankenfield 2005](https://pubmed.ncbi.nlm.nih.gov/15883556/)) from the seven-day mean
  weigh-in and the Health profile, + walking 0.5 kcal/kg/km of distance outside runs (ACSM; leans
  low: [2020](https://pubmed.ncbi.nlm.nih.gov/32555022/)), + running kg × (0.001 × m run +
  0.0045 × m climbed), about 1 kcal/kg/km
  ([Margaria 1963](https://doi.org/10.1152/jappl.1963.18.2.367)), + digestion: 20% of protein
  and 5% of carb energy, or 5% of the energy when a macro is unknown
  ([Westerterp 2004](https://doi.org/10.1186/1743-7075-1-5)).
- Deviation: HealthKit doesn't split walking inside a run, so a run's whole distance counts at
  the running rate.
- Lifting and other workouts' Apple energy, and Apple's active + basal energy, are shown beside
  it, never added: non-walking activity moves total energy as much as steps do
  ([Ohkawara 2011](https://pmc.ncbi.nlm.nih.gov/articles/PMC3245484)).

## Workouts

- Workouts are Apple's (the Workout app's records in Health); the page reads each one's samples
  when it opens and stores nothing. Strain per workout comes from the Strain score.
- Splits come from the cumulative distance samples, interpolated at each km or mile; a last part under
  50 m is dropped. Best efforts are the fastest stretch of the distance over any start.
- Heart-rate zones are shares of heart-rate reserve (Karvonen) on the Strain anchors: Z1 below
  60%, then 70, 80 and 90%. Each sample counts until the next, at most 30 s.
- **Pace at the same heart rate**, a labelled estimate: each run's pace scaled to a reference
  heart rate (the median run heart rate, nearest 5 bpm) as pace × (HR − rest) / (ref − rest),
  weekly means over 8 weeks, shown from 2 weeks. On flat ground running VO2 above rest grows
  with speed ([ACSM equation](https://www.depts.ttu.edu/ksm/_documents/grad/acsm_comps/6c-23-2013_HFI_Metabolic_Calculations.pdf)),
  and %HRR tracks %VO2R ([Swain & Leutholtz 1997](https://scilit.net/publications/45f098e5d33c41d8d771ea66fe49d00e)).
  That study was in cycling, and HRR drifts above VO2R in long efforts
  ([2014](https://pubmed.ncbi.nlm.nih.gov/24376318/),
  [Wynne 2023](https://jcep.kglmeridian.com/downloadpdf/view/journals/ceph/12/3/article-p65.pdf)),
  so only 15–90 min runs with 80% heart-rate cover and 20 bpm above rest count; hills and heat
  are not corrected.
- The route is a drawn line with no map: map tiles would be a network request.

## Food

- The weekly calorie bank's budget is the sum of each day's goal in the week (the chosen first
  day), the days after today included. A finished day with food logged banks its goal minus what
  was eaten; a day with nothing logged neither banks nor spends, and days before the first goal
  are left out. Today's allowance is its goal plus the bank spread evenly over the days left
  (or the whole bank, by preference), never below BMR; the daily goal itself never moves.
- Beside the bank, the finished logged days' gap to the maintenance estimate, with a kg labelled
  as an estimate at 7,700 kcal per kg (the 3,500 kcal per lb rule). That rule overstates the
  deficit a lean person needs, since the energy in lost tissue depends on body fat
  ([Hall 2008](https://pubmed.ncbi.nlm.nih.gov/17848938/)), so it is shown as rough only.
- Protein left for dinner appears on today while dinner is empty: the saved meals that fit the
  calories left, nearest the protein gap, at most two.
- **Adding food** (accepted from the flow mockups): the Food page's four buttons open one
  searchable list (recent, My foods, saved meals; New food, Scan barcode). A food opens its
  amount: quick picks, what it adds and leaves of the goal, and the meal by time of day. A new
  food needs a name and calories; blanks stay unknown, not zero. Holding a meal saves, edits or
  deletes it. A new goal starts today, its 4/4/9 macro energy checked against its calories.

## Lifts

Accepted from the flow mockups, around the accepted session page.

- **Between sessions:** the next workout in the split's order, when it was last done, its
  exercises, its length (40 s per planned set plus rest) and this morning's Recovery; the week's
  sessions and sets against last week's same days; recent sessions.
- **The session:** one table per exercise (set, last time, load, reps, ✓). Grey fields repeat
  the set before, else the same set last time; ✓ logs, a swipe deletes. Changes apply to the
  stored session, so a screen a reload behind can't drop a set.
- **Rest:** a ring counts down the split's rest (2:30 unless set) after each logged set, with
  −15 s, +15 s and skip; its stored end survives a relaunch and a local notification marks it.
- **Adding an exercise:** one form, past exercises above it; loads compare only within the same
  name, load type and setup.
- **The split:** workouts in rotation order, each a page of exercises (drag, swipe to remove)
  with their sets and rest.
- **Finishing:** the summary shows records and each exercise's best set against last time, and
  the Save to Apple Health switch (off by default, remembered).

## Body

Accepted from the flow mockups' first options, around the accepted Body page.

- **The page:** the 7-day mean with the 4-week trend (the least-squares slope of the daily
  weights, needing four weighed days over two weeks) and the body goal; the 12-week chart of
  daily weights, the mean and the goal's target line; the weekly change, accented on target; the
  latest tape with each site's change over four weeks; the newest two photo sets; the scale
  against the food log. Weights read in the Settings unit, else as weighed (the page
  in the latest weigh-in's); tape in inches or cm.
- **Weighing in:** a + on the hero opens a sheet starting at the last weigh-in, with ±0.1 steps,
  kg or lb and the time; it saves to Apple Health. The day's first weigh-in is its weight; later
  ones are listed as not counted. The list under the chart groups them by week with the week's
  mean; a tap corrects one, a swipe deletes it, and Health follows.
- **Tape:** one form with every site, last time's value in grey; a blank site is skipped.
  Measuring again the same day edits that day's session.
- **Photos:** front, side and back in turn with last time's same-pose photo faint on top, a
  10-second timer and the camera switch; each is checked before it is kept. Comparing shows two
  days side by side for one pose, each with that day's 7-day mean.
- **The body goal:** cut, maintain or bulk, a rate per week (up to 1.5 kg) and an optional end
  date, with where the rate ends near. It starts today; earlier days keep their phase. A cut or
  bulk week is on target when it changes at least the rate; a maintain week within 0.25 kg. The
  goal never changes the food goal.
- **Scale against the food log:** over the last four finished weeks, the days with food logged
  and a maintenance estimate (at least seven) predict a weekly change at 7,700 kcal per kg
  ([Food](#food) explains why it is rough), shown beside the scale's 4-week trend.

## Trends

The accepted phase 3 Trends page, without its pairs card (out of scope, features.md).

- One metric at a time from chips (Recovery, HRV, Sleeping HR, Sleep, Strain, Steps, Weight,
  Calories) over 7 days, 30 days or 3 months: its line with average, low, high and latest, then
  every other metric over that range with its average, a sparkline and latest.
- Missing days are left out, never zero. Strain, steps and calories build through the day, so
  they count finished days and end yesterday; the nightly metrics and weight include today.
  Weight is the 7-day mean on each weighed day; calories are the days with food logged.

## Settings

The mocked page, opened from Today's gear (`-FlowStateTab settings` in demo mode); features.md
lists its rows. Units change only display and entry: weight as weighed, kg or lb; tape in or cm
(stored in inches); km or mi (metres); kcal or kJ (kcal). Calories left alone in a form keep their
exact value. The 5 km best and 100 km month keep their names in miles; climb stays in metres. The
signing row is green, amber at 2 days left and red at 1.
