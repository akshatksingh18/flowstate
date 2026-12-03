# Architecture

How FlowState is built and why. Accepted decisions are marked; open ones live in
[todo.md](todo.md#open-decisions).

## Platform

- **Native SwiftUI, iPhone only** (accepted). HealthKit, background delivery and Swift Charts are
  first-class in Swift; a Flutter bridge would sit between the app and its only data source.
- **No own Watch app at launch** (accepted). Sideloaders don't rewrite a Watch companion's
  bundle-ID link (WHOOP had to strip its own), and Apple's Workout app already records runs.
- **Fresh repository** (accepted). WHOOP stays the untouched fallback; a fork would delete most of it.
- **iOS 26.0 minimum** (accepted), since CI builds with Xcode 26.6.

## Data ownership

| Data | Owner | Notes |
|---|---|---|
| Heart rate, HRV, resting HR, respiratory rate, wrist temperature, SpO2, VO2 max | Apple Health | Read only |
| Sleep stages | Apple Health | Read only; our Sleep score derives from them |
| Steps, distance, active/basal energy, exercise minutes | Apple Health | Read with statistics queries, which deduplicate iPhone and Watch |
| Workouts with routes (Apple Workout app) | Apple Health | Read only; we add our own analysis |
| Food diary, My foods, saved meals, goals | FlowState | Written to Apple Health as dietary energy and macros (accepted) |
| Body weight | FlowState | Written to Apple Health (accepted) |
| Other apps' weights (smart scale) | Apple Health | Read; copied beside weigh-ins, not backed up |
| Measurements, progress photos, treadmill sessions | FlowState | Stay in the app |
| Lift log (sets, reps, load, rest) | FlowState | Optionally a strength workout in Health (accepted, [Lifts](#lifts)) |
| Daily inputs (one digest per day of the Health values the scores use) | FlowState | Computed, versioned, recomputable from Health |
| Recovery, Strain, Sleep scores and calories burned | FlowState | Computed on the fly from the stored digests ([Scores](#scores)) |
| Date of birth, biological sex, height | Apple Health | Read only, for Strain, Sleep need, BMR, waist to height |

- **Scores are our own** (accepted). Apple's Readiness, Sleep Score, Training Load and Vitals aren't
  exposed to apps ([research](research/healthkit-data.md#what-apple-keeps-to-itself)). Ours come from
  the raw data, each with its inputs visible.
- **Starts empty** (accepted). No WHOOP history, food or body data is imported.
- **Recompute, don't copy:** every score stores its algorithm version, so a formula change
  recomputes history from Health rather than editing old rows.

## Code map

Dependencies point down: screens (`Features/`) and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Scores/` → `Health/`, `Store/` →
Foundation. In each domain, `*Models.swift` holds the values, `*Log.swift` the stored operations
and their rules, `*Progress.swift` the pure analysis. An area's tests are in
`Tests/<Area>Tests.swift`.

| To change | Go to (`FlowState/`) |
|---|---|
| Launch, the one container (built before any scene), foreground refresh; the Face ID lock and cover | `App/` (`FlowStateApp`, `AppLock`), `Features/Root/LockCover.swift` |
| Debug-only demo launch for CI screenshots (no HealthKit) | `App/DemoData.swift`, `Features/Root/DemoPage.swift` |
| Which Health types are read, written or observed | `Health/HealthCatalog.swift` |
| One day's raw Health values | `Health/HealthReader.swift` |
| Observers, anchors, which days recompute | `Health/HealthSync.swift`, `SyncState.swift`, `HealthChanges.swift`, `Scores/AffectedDays.swift` |
| Samples as plain values, Apple's merged samples | `Health/HealthSamples.swift` |
| What an owned value writes to Health, tombstones | `Health/HealthWritable.swift` |
| How and when writes reach Health | `Health/HealthWriteBack.swift` |
| Sleep nights, RMSSD, waking heart-rate minutes, the daily digest | `Scores/SleepNights.swift`, `HeartRateVariability.swift`, `HeartRateMinutes.swift`, `DailyInputs.swift` |
| Baselines, the score history, age/sex/height | `Scores/Baseline.swift`, `Statistics.swift`, `ScoreHistory.swift`, `ScoreOutcome.swift`, `Profile.swift` |
| Recovery, Strain, Sleep | `Scores/Recovery.swift`, `Strain.swift`, `SleepScore.swift` |
| Calories burned (Energy v2), learned calories | `Scores/Energy.swift`, `LearnedMaintenance.swift`, `Lifts/LiftEnergy.swift`, `Workouts/Treadmill.swift`, `App/ScreenDataEnergy.swift` (digestion: `Food/Nutrients`) |
| Schema versions and migrations | `Store/Schema.swift` |
| Saving and loading owned values; a new owned kind | `Store/RecordStore.swift` (a new kind is a `StoredValue` struct, no schema change) |
| Stored daily digests; other apps' weights | `Store/SummaryStore.swift`, `HealthWeights.swift` |
| Export and restore, encryption | `Store/Backup.swift`, `BackupCrypto.swift` |
| The automatic backup: when it is due and what it keeps, the folder it writes to, its password in the Keychain | `Store/` (`AutoBackupState`, `AutoBackupFolder`, `AutoBackup`, `Keychain`) |
| What is reminded of and when: an old or stopped backup, the install's end | `Store/Reminder.swift` |
| Foods, diary entries, saved meals, goals, nutrient totals | `Food/FoodModels.swift`, `Nutrients.swift`, `FoodLog.swift` |
| Food form numbers, blank-means-unknown nutrients, the macro check; the add-food list | `Food/FoodForm.swift`, `FoodPicker.swift` |
| The usual meal; a meal to fill in and its list | `Food/UsualMeal.swift`, `MealFill.swift` |
| A meal as one sentence: its words and amounts, which foods they mean, your own words for a food | `Food/` (`MealWords`, `MealSentence`; `FoodWord`) |
| A recipe, its pot and saving it | `Food/Recipe.swift`, `RecipeLog.swift` |
| Barcode lookup and its gates; bundled USDA foods; a label's text read | `Food/OpenFoodFacts.swift`, `USDAFoods.swift` and `.json`, `LabelReader.swift` |
| The weekly calorie bank | `Food/CalorieBank.swift` |
| Weekly goal check-in: rules, Use and Undo, words, card | `Food/GoalCheckIn`, `App/ScreenDataCheckIn`, `Features/Food/` (`CheckInWords`, `CheckInPanel`) |
| A stretch of days' totals, and which look whole | `Food/FoodDays.swift` |
| Splits, workouts, sets; supersets | `Lifts/LiftModels.swift`, `LiftLog.swift`, `Superset.swift` |
| Best set, trend, records; a barbell's plates | `Lifts/LiftProgress.swift`, `LiftPlates.swift` |
| Rep ranges and when to go up | `Lifts/RepRange.swift` |
| Swap for today; exercise notes | `Lifts/LiftSwap.swift`, `ExerciseNote.swift`; `Features/Lifts/` (`SwapExerciseView`, `ExerciseNoteView`) |
| Muscles, which an exercise works, the week's sets for each; the 8-week strength line | `Lifts/Muscle.swift`, `MuscleWeek.swift`, `StrengthTrend.swift` |
| The split's rotation, session length, planned sets and rest, the next set's suggestion, the week's count | `Lifts/LiftPlan.swift` |
| Saving a lift session to Health as a strength workout | `Health/LiftHealthWriter.swift` |
| Weight, measurements, photos, goal phases | `Body/BodyModels.swift`, `BodyLog.swift` |
| Seven-day mean, week blocks, change, phase in force; the 4-week trend, the goal's target line, the scale against the food log, the weigh-in list, photo sets | `Body/BodyProgress.swift` |
| The one thing said about a cut | `Body/CutCheck.swift` |
| Waist to height (its line: `Features/Body/BodyModel.swift`) | `Body/WaistToHeight.swift` |
| Whether Today asks for the morning's weight | `Body/MorningWeight.swift` |
| Photo re-encoding and metadata stripping | `Body/ProgressPhotoEncoder.swift` |
| Splits, best efforts, zones, pace at the same heart rate; treadmill sessions | `Workouts/WorkoutModels.swift`, `WorkoutProgress.swift`, `TreadmillLog.swift`; `Features/Workouts/Treadmill*` |
| One workout's distance, heart-rate and route samples, read when its page opens | `Health/WorkoutDetailReader.swift` |
| Owned data the screens read; the preferences (week start, sleep target, bank spread, units, Health switches); export and restore | `App/ScreenData.swift`, `Store/Preferences.swift`, `Store/Units.swift` |
| One-tap saves and undo, Today's inputs and way back | `App/ScreenDataTaps.swift` |
| Logging a sentence, recipes and the fridge's data | `App/ScreenDataMeals.swift`, `Food/SentenceLog.swift` |
| The icon's long press | `Shortcuts/` (`QuickAction` its items, `QuickActionItems` iOS's side, `LaunchRequest` what it opens) |
| Siri and Shortcuts: what each does, what it says, its card | `Shortcuts/` (`LogUsualMealIntent`, `LogFoodIntent`, `DailyIntents`, `FlowShortcuts`; `ShortcutWords`; `MealCard`) |
| Colours, type, panels, rings, meters, charts, number and time wording, vibrations | `Features/Design/` (`Theme`, `Tone`, `Panel`, `Ring`, `Charts`, `Format`, `Haptics`) |
| What each page's explanation says, and the line and sheet that show it; a note that opens something | `Features/Design/` (`HowItWorks`, `HowLink`; `NoteRow`) |
| The toast with Undo, a row with +, a − or + button, chips that wrap | `Features/Design/` (`UndoToast`, `AddRow`, `StepButton`, `ChipRow`) |
| Text that follows the phone's text size, and rows that stack at large sizes | `Features/Design/TextSize.swift` |
| The day control and its month; the usual range and the chart that shows it | `Features/Design/` (`DayControl`, `MonthGrid`; `UsualRange`, `UsualChart`) |
| Tabs, the lift session above the tab bar, which page a tab tap shows | `Features/Root/` (`RootView`, `AppTab`, `SessionAccessory`, `TabPages`) |
| A screen: its pure model and its view | `Features/<Screen>/<Screen>Model.swift`, `<Screen>View.swift` (Recovery, Strain, Sleep with `SleepTimeline`, Food, Body, Trends; Train's switch `TrainView`, Workouts with its detail page and `RecentWorkouts`) |
| Today: sentence, next and done, food line, week line and page, morning weight, way back after a break | `Features/Today/` (`TodaySentence`, `TodayNext`, `FoodHeadline`, `FuelLine`, `WeekLine`, `WeekView`, `StreaksModel`; `MorningWeightPanel`, `WeightStepper`; `WayBack`, `WayBackCard`) |
| Add-food sheets, the goal, copying a meal or day (`CopyDayView`), barcode camera, calories burned (`CaloriesBurnedPanel`, `BurnedModel`), an amount and its picks (`AmountField`), a meal to fill in (`MealFillView`), label camera (`LabelScanView`) | `Features/Food/` |
| A typed meal's words, rows, one food's sheet; a recipe's words, editor, portions, pot; the fridge | `Features/Food/` (`MealSentenceModel`, `MealSentenceRows`, `MealItemView`; `RecipeModel`, `RecipeEditorView`, `RecipePortionView`, `RecipeSheet`, `FridgePanel`) |
| Lift screens, wording (`LiftText`), rest alert (`RestAlerts`); next set (`NextSetBlock`), bottom strip (`RestStrip`), rep range and muscles (`ExerciseAimFields`), muscle and strength lists (`StrengthSections`) | `Features/Lifts/` |
| Where weight is heading, in words | `Features/Body/BodyHeading.swift` |
| Body sheets and pages: weigh-in and list, tape, goal, progress camera and capture, photo compare, thumbnails | `Features/Body/` (`WeighInView`, `WeighInsView`, `MeasurementsView`, `BodyGoalView`, `ProgressCameraView`, `PhotoCamera`, `PhotoCompareView`, `PhotoThumbnail`) |
| Settings: wording, page, the export shared with the reminder; the CSV spreadsheet, zip and sheet | `Features/Settings/` (`SettingsModel`, `SettingsView`, `BackupExport`; `Spreadsheet`, `SpreadsheetZip`, `SpreadsheetView`), `App/ScreenDataSpreadsheet.swift` |
| Automatic backup's setup | `Features/Settings/AutoBackupView.swift` |
| A reminder's sheet and notifications | `Features/Settings/` (`ReminderView`, `ReminderAlerts`) |
| Asking for Health access (Today, diagnostics) | `Health/HealthProbe.swift` |
| The diagnostic screen | `Probe/` |

## Sync and storage

- **SwiftData, local only** (accepted), a `VersionedSchema` with a migration plan. v3 holds the
  daily digests, other apps' weights from Health and one generic table of owned values (food,
  lifts, body, Health tombstones), each a JSON row keyed `<kind>/<uuid>`. A new kind or an optional field needs no migration; a
  renamed or removed field does.
- **Health write-back:** food (energy, protein, carbs, fat, fiber) and weigh-ins are written after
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
- **A day** is the calendar day; it reads from noon the day before. Its main sleep is the longest
  session ending that day (asleep samples over 2 h apart split sessions), from Watch samples
  when the session has any, overlaps counted once; the rest are naps. Overnight values come only
  from inside the main sleep and stay empty without one.
- **RMSSD:** beat intervals outside 0.3 to 2.0 s, after a Watch gap, or over 20% from the previous
  interval are dropped; a series needs 20 differences; the night's value is the median series.
- **Backup file** (`FlowState-<date>.fsbackup`; free signing makes reinstalls likely, and an
  uninstall loses the store): `FSBK`, format byte, PBKDF2-HMAC-SHA256
  iterations (600,000) and a 16-byte salt, then AES-256-GCM with the header authenticated. A
  restore decodes everything before replacing all rows in one transaction; sync anchors stay out.
  Format 2 carries the owned values; format 1 still restores. Settings exports to Files (password
  typed twice, 8+ characters) and restores after a warning; the last export's date lives outside the
  store. The spreadsheet export (4 CSV files in a zip, deleted when its sheet closes) is not encrypted
  and never restores.
- **Automatic backup** (off until turned on in Settings): a Files folder and a password once; the app then
  writes the same encrypted file there when opened, at most daily and only after a change, and deletes its
  own past the newest 5. The password stays in this phone's Keychain. A folder in iCloud Drive leaves the
  phone, encrypted: Akshat's choice. A failure shows in Settings and on Today and is tried at every opening.
- **Shortcuts** are App Intents inside the app, no extension, using `ScreenData` and `HealthSync` like a
  screen, even under the Face ID lock.
- **Reminders:** a stopped automatic backup, else (without one) a backup over 14 days old or none since the
  first launch; the install ending today or tomorrow comes first. Each is a Today row ("Remind me
  tomorrow" puts it off) and one 9:00 notification (the 15th day; the day before the install ends), set
  at each opening. Permission is asked when the row is first opened.

## Scores

Formulas and their sources, run pace included: [scores.md](scores.md).

## Workouts

- Workouts are Apple's (the Workout app's records in Health); the page reads each one's samples
  when it opens and stores nothing. Strain per workout comes from the Strain score.
- Splits: cumulative distance samples interpolated at each km or mile; a last part under
  50 m is dropped. Best efforts are the fastest stretch of the distance over any start.
- Heart-rate zones are shares of heart-rate reserve (Karvonen) on the Strain anchors: Z1 below
  60%, then 70, 80 and 90%. Each sample counts until the next, at most 30 s (or its own length).
- The route is a drawn line with no map: map tiles would be a network request.

## Food

- The weekly calorie bank's budget is the sum of each day's goal in the week (the chosen first
  day), the days after today included. A finished day with food logged banks its goal minus what
  was eaten; a day with nothing logged neither banks nor spends, and days before the first goal
  are left out. Today's allowance is its goal plus the bank spread evenly over the days left
  (or the whole bank, by preference), never below BMR; the bank never moves the daily goal.
- Beside the bank, the finished logged days' gap to calories burned, with a kg labelled rough at
  7,700 kcal per kg (3,500 per lb): the rule overstates a lean person's deficit, as lost tissue's
  energy depends on body fat ([Hall 2008](https://pubmed.ncbi.nlm.nih.gov/17848938/)).
- Protein left for dinner appears on today while dinner is empty: the saved meals that fit the
  calories left, nearest the protein gap, at most two.
- **Adding food**: the Food page's buttons and Today's Log food open one list (Recent, My foods,
  Saved meals; search covers all). It stays open: + logs the amount shown; a bar totals the visit,
  with Undo. Foods in that meal on 2 of the last 14 days come first. A meal's + opens it for that
  meal, else the time of day picks. A name opens its amount. New foods need a name and
  calories; blanks stay unknown, not zero. A meal's ••• copies an earlier day's, saves, edits or
  deletes it. A new goal starts today, its 4/4/9 macro energy checked against its calories.
- **A meal to fill in** (the usual meal's row; the add-food list, not snacks): foods had at that meal on
  2 of the last 14 days, plus added, less removed (12 at most), each an empty box in its own unit with
  last time's amount to tap in; Same as last time fills all. One button logs, with Undo.
- **USDA foods**: 321 generic foods per 100 g from FoodData Central's Foundation Foods (April 2026,
  CC0), bundled, so a search sends nothing; foods without energy are left out. Logging one, marked
  USDA, copies it into My foods.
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
- **The fridge** on the Food page: each pot cooked in the last 4 days with portions left, counted from
  what was logged since. + logs one, Someone ate one takes one off unlogged, Finished ends the pot; its
  name opens the portions, the recipe and Cook it again.

## Lifts

- **Between sessions:** the next workout in the split's order, when it was last done, its
  exercises, its length (40 s per planned set plus rest) and this morning's Recovery; the week's
  sessions and sets against last week's same days; recent sessions; a treadmill session.
- **The session:** one table per exercise (set, last time, load, reps, ✓). Grey fields repeat
  the set before, else the same set last time; ✓ logs, a tap corrects a logged set, a swipe
  deletes. A bar over the keyboard steps the number (5 lb, 2.5 kg, 1 rep), names a barbell's
  plates and logs the set. The screen stays on; changes apply to the stored session. An
  exercise's ••• shows its history.
- **Swap for today:** before an exercise's first set, swap offers past ones with its main muscle (up to
  8, with last time), then all; the split stays, and Undo returns it.
- **Notes:** one per exercise name, up to 200 characters, under the name in any workout.
- **Rest:** a bottom strip counts down the exercise's rest after each set (unset: 1:30 for only biceps,
  triceps, shoulders, calves or abs, as past 90 s adds no growth
  ([2024](https://doi.org/10.3389/fspor.2024.1429789)); else 2:30), with −15 s,
  +15 s and Skip; an alert marks its end. It asks how many more reps the set had in it (0 to 4+),
  optional: 1–3 left does about as well as failure
  ([2026](https://doi.org/10.3390/muscles5030061), [2024](https://doi.org/10.1007/s40279-024-02069-2)).
- **Drop sets:** Log and drop opens a set about 20% lighter with no rest; it counts in the week's sets,
  never in a comparison or record.
- **Supersets:** two paired exercises alternate with no rest between, then the longer rest; volume and
  gains hold in less time ([2025](https://doi.org/10.1007/s40279-025-02176-8)).
- **Warm-ups:** a tap on the next set's number makes it a warm-up. They are kept and compared with
  last time's, start no rest, and count in no total, record or estimate.
- **Rep range:** an exercise may aim for one. Every planned set at its top, on the heaviest load, says
  to go up one step next time.
- **Adding an exercise:** one form, past exercises above it; loads compare only within the same
  name, load type and setup.
- **The split:** workouts in rotation order, each a page of exercises (drag, swipe to remove)
  with their sets and rest.
- **Sets per muscle:** this week's sets (drop sets too) beside a usual week (the mean of the lifted weeks in
  the last 8, from 2). A main muscle counts one, a helper half, the best-fitting count in 67 studies
  ([2025](https://doi.org/10.1007/s40279-025-02344-w)); no target is set. The muscles are guessed from
  the name, changed where the exercise is edited, and hold for every past session.
- **Strength:** the line through each session's best estimate (Epley, sets of 10 reps or fewer:
  [2023](https://doi.org/10.1007/s40279-023-01937-7)) over 8 weeks, from 4 sessions over 3 weeks, the
  five most done. A 1-rep max shows only where the whole load is known. Under 2% is no clear change, as
  a real test varies 4.2% ([2020](https://doi.org/10.1186/s40798-020-00260-z)).
- **Finishing:** the summary shows the calories (a range), records, each
  exercise's best set against last time, and the Save to Apple Health switch (off by default, remembered).

## Body

- **The page:** the 7-day mean with the 4-week trend (the least-squares slope of the daily
  weights, needing four weighed days over two weeks) and the body goal; the 12-week chart of
  daily weights, the mean and the goal's target line; the weekly change, accented on target; the
  latest tape with each site's change over four weeks; the newest two photo sets; the scale
  against the food log. Weights read in the Settings unit, else as weighed (the page
  in the latest weigh-in's); tape in inches or cm.
- **Weighing in:** the hero's Log weight opens a sheet starting at the last weigh-in, with ±0.1 steps,
  kg or lb and the time; it saves to Apple Health. The day's first weigh-in is its weight; later
  ones are listed as not counted. The list under the chart groups them by week with the week's
  mean; a tap corrects one, a swipe deletes it, and Health follows. Another app's weights (a smart
  scale) join every use, marked with the app, and change only there.
- **Tape:** one form with every site, last time's value in grey; a blank site is skipped; again the
  same day edits that day's session.
- **Photos:** front, side and back in turn with last time's same-pose photo faint on top, a
  10-second timer and the camera switch; each is checked before it is kept. Comparing shows two
  days side by side for one pose, each with that day's 7-day mean.
- **The body goal:** cut, maintain or bulk, an optional goal weight, a rate per week (up to 1.5 kg)
  and an optional end date, with where the rate ends near. It starts today; earlier days keep
  their phase. Without a goal weight, where the rate leads by the end date is one. The arrival date
  extends the 4-week trend in a line (none under 0.05 kg a week, away from the goal or past 104
  weeks). A cut or bulk week is on target when it changes at least the rate; a maintain week within 0.25 kg. The
  food goal changes only by a tap on the weekly check-in ([scores.md](scores.md)).
- **Scale against the food log:** over the last four finished weeks, the days with food logged
  and a calories-burned estimate (at least seven) predict a weekly change at 7,700 kcal per kg
  ([Food](#food) explains why it is rough), shown beside the scale's 4-week trend.
