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
| Measurements, progress photos, treadmill sessions | FlowState | Stay in the app |
| Night tags (tapped, drinks, dropped automatic tags) | FlowState | Stay in the app; in the backup and spreadsheet, never written to Health |
| Problem reports (crashes and freezes from MetricKit) | Apple, on the phone | Files in Application Support, newest 20 in 90 days; not in the backup or spreadsheet; leave only when shared |
| Lift log (sets, reps, load, rest) | FlowState | Optionally a strength workout in Health (accepted, [Lifts](features.md#lifts)) |
| Daily inputs (a digest per day of the values the scores use) | FlowState | Computed, versioned, recomputable from Health |
| Recovery, Strain, Sleep scores and calories burned | FlowState | Computed on the fly from the stored digests ([Scores](#scores)) |
| Date of birth, biological sex, height | Apple Health | Read only, for Strain, Sleep need, BMR, waist to height |
| State of Mind (moods you log) | Apple Health | Read into the daily digest for Felt and Low mood; never written |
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
- **Starts empty** (accepted). No WHOOP history, food or body data is imported.
- **Recompute, don't copy:** every score stores its algorithm version; a formula change
  recomputes history from Health.

## Code map

Dependencies point down: screens (`Features/`) and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Tags/`, `Scores/` → `Health/`, `Store/` →
Foundation. In each domain, `*Models.swift` holds the values, `*Log.swift` the stored operations
and their rules, `*Progress.swift` the pure analysis. An area's tests are in
`Tests/<Area>Tests.swift`.

| To change | Go to (`FlowState/`) |
|---|---|
| Launch, the one container (built before any scene), foreground refresh; the Face ID lock and cover | `App/` (`FlowStateApp`, `AppLock`), `Features/Root/LockCover.swift` |
| Debug-only demo launch for CI screenshots (no HealthKit) | `App/DemoData.swift`, `DemoTags.swift`, `DemoProblems.swift`, `DemoMoods.swift` (and mindful minutes), `DemoWater.swift`, `DemoFitness.swift`, `Features/Root/DemoPage.swift` |
| Which Health types are read, written or observed | `Health/HealthCatalog.swift` |
| One day's raw Health values | `Health/HealthReader.swift` |
| Observers, anchors, which days recompute | `Health/HealthSync.swift`, `SyncState.swift`, `HealthChanges.swift`, `Scores/AffectedDays.swift` |
| Samples as plain values, Apple's merged samples | `Health/HealthSamples.swift` |
| What an owned value writes to Health, tombstones | `Health/HealthWritable.swift` |
| How and when writes reach Health | `Health/HealthWriteBack.swift` |
| Sleep nights, RMSSD, waking heart-rate minutes, the daily digest, logged moods | `Scores/SleepNights.swift`, `HeartRateVariability.swift`, `HeartRateMinutes.swift`, `DailyInputs.swift`, `MoodLog.swift`, `HeartAlert.swift` (Watch alerts, their day) |
| Baselines, the score history, age/sex/height | `Scores/Baseline.swift`, `Statistics.swift`, `ScoreHistory.swift`, `ScoreOutcome.swift`, `Profile.swift` |
| Recovery, Strain, Sleep; sleep regularity, vitals, tonight's bedtime, the night's heart rate | `Scores/` (`Recovery`, `Strain`, `SleepScore`, `SleepRegularity`, `Vitals`, `BedtimePlan`, `NightHeart`) |
| Calories burned (Energy v2), learned calories | `Scores/Energy.swift`, `LearnedMaintenance.swift`, `Lifts/LiftEnergy.swift`, `Workouts/Treadmill.swift`, `App/ScreenDataEnergy.swift` (digestion: `Food/Nutrients`) |
| Schema versions and migrations | `Store/Schema.swift` |
| Saving and loading owned values; a new owned kind | `Store/RecordStore.swift` (a new kind is a `StoredValue` struct, no schema change) |
| Stored daily digests; other apps' weights | `Store/SummaryStore.swift`, `HealthWeights.swift` |
| Export and restore, encryption | `Store/Backup.swift`, `BackupCrypto.swift` |
| The automatic backup: when it is due and what it keeps, the folder it writes to, its password in the Keychain | `Store/` (`AutoBackupState`, `AutoBackupFolder`, `AutoBackup`, `Keychain`) |
| What is reminded of and when: an old or stopped backup, the install's end | `Store/Reminder.swift` |
| Foods, diary entries, saved meals, goals, nutrient totals | `Food/FoodModels.swift`, `Nutrients.swift`, `FoodLog.swift` |
| Food form numbers, blank-means-unknown nutrients, the macro check; quick add's; the add-food list | `Food/FoodForm.swift`, `QuickAddForm.swift`, `FoodPicker.swift` |
| The usual meal; a meal to fill in and its list | `Food/UsualMeal.swift`, `MealFill.swift` |
| A meal as one sentence: its words and amounts, which foods they mean, your own words for a food | `Food/` (`MealWords`, `MealSentence`; `FoodWord`) |
| A recipe, its pot and saving it | `Food/Recipe.swift`, `RecipeLog.swift` |
| Barcode lookup and its gates; bundled USDA foods; a label's text read | `Food/OpenFoodFacts.swift`, `USDAFoods.swift` and `.json`, `LabelReader.swift` |
| The weekly calorie bank | `Food/CalorieBank.swift` |
| Weekly goal check-in: rules, Use and Undo, words, card | `Food/GoalCheckIn`, `App/ScreenDataCheckIn`, `Features/Food/` (`CheckInWords`, `CheckInPanel`) |
| A stretch of days' totals, and which look whole; a day's eating window and the week's average | `Food/FoodDays.swift`, `EatingWindow.swift` |
| Water: a drink, its buttons and day; saving it; the panel, other apps' water and its words | `Food/Water.swift`, `WaterLog.swift`, `App/ScreenDataWater.swift`, `Features/Food/WaterPanel.swift` |
| Night tags: a night's record, the automatic rules, effects with their likely range; what the rules read and Undo | `Tags/` (`NightTags`, `TagLog`, `AutoTags`, `TagEffect`, `TagCompanions`), `App/ScreenDataTags.swift` |
| Heart alerts on Today's Recovery card and page, their sheet and words | `Features/Recovery/` (`HeartAlertView`, `HeartAlertWords`) |
| Tags on screen: Today's Last night card, the Tags page, its words and dots (Recovery's card and line use them) | `Features/Today/` (`LastNightTags`, `LastNightCard`), `Features/Trends/` (`TagsView`, `TagWords`, `TagDots`, `TagCompanionPanel`) |
| Problem reports: kept files and the tab on screen; MetricKit's hand-over; the list, words and Today's note | `Store/ProblemLog.swift`, `App/ProblemReceiver.swift`, `Features/Settings/` (`ProblemReportsView`, `ProblemWords`), `Features/Today/ProblemNoteCard.swift` |
| What's new: each build's changes; the build last seen, set at launch (none stored: an update if a sync ran before, else a first install); Today's row and its sheet | `Features/Today/WhatsNew.swift`, `WhatsNewRow.swift` |
| Splits, workouts, sets; supersets | `Lifts/LiftModels.swift`, `LiftLog.swift`, `Superset.swift` |
| Best set, trend, records; a barbell's plates | `Lifts/LiftProgress.swift`, `LiftPlates.swift` |
| Rep ranges and when to go up | `Lifts/RepRange.swift` |
| Swap for today; exercise notes | `Lifts/LiftSwap.swift`, `ExerciseNote.swift`; `Features/Lifts/` (`SwapExerciseView`, `ExerciseNoteView`) |
| Muscles, which an exercise works, the week's sets for each; the 8-week strength line | `Lifts/Muscle.swift`, `MuscleWeek.swift`, `StrengthTrend.swift` |
| The split's rotation, session length, short sessions, planned sets and rest, the next set's suggestion, the week's count | `Lifts/LiftPlan.swift` |
| Saving a lift session to Health as a strength workout | `Health/LiftHealthWriter.swift` |
| Weight, measurements, photos, goal phases | `Body/BodyModels.swift`, `BodyLog.swift` |
| Seven-day mean, week blocks, change, phase in force; the 4-week trend, the goal's target line, the scale against the food log, the weigh-in list, photo sets | `Body/BodyProgress.swift` |
| The one thing said about a cut | `Body/CutCheck.swift` |
| Waist to height (its line: `Features/Body/BodyModel.swift`) | `Body/WaistToHeight.swift` |
| Whether Today asks for the morning's weight | `Body/MorningWeight.swift` |
| Photo re-encoding, metadata stripping | `Body/ProgressPhotoEncoder.swift` |
| Splits, efforts, zones, pace at a heart rate; treadmill; Fitness; exercise minutes, run jumps, a run's trace, easy and hard, a lift's heart | `Workouts/` (`WorkoutModels`, `WorkoutProgress`, `TreadmillLog`, `Fitness`, `ActivityWeek`, `RunJump`, `RunTrace`, `RunIntensity`, `SessionHeart`), `Health/FitnessReader.swift`; `Features/Workouts/` (`Treadmill*`, `Fitness*`, `TrainingLoadPanels`, `RunPanels`) |
| Samples read when a page opens: one workout's; heart rate over a night or lift session | `Health/WorkoutDetailReader.swift`, `HeartRateReader.swift` |
| Owned data the screens read; the preferences (week start, sleep target, bank spread, units, Health switches, rest mode, reminders); export and restore; the Body page's data | `App/ScreenData.swift`, `ScreenDataBody.swift`, `Store/Preferences.swift`, `Store/Units.swift` |
| One-tap saves and undo, Today's inputs and way back | `App/ScreenDataTaps.swift` |
| Logging a sentence, recipes and the fridge's data | `App/ScreenDataMeals.swift`, `Food/SentenceLog.swift` |
| The icon's long press | `Shortcuts/` (`QuickAction` its items, `QuickActionItems` iOS's side, `LaunchRequest` what it opens) |
| Siri and Shortcuts: what each does, what it says, its card | `Shortcuts/` (`LogUsualMealIntent`, `LogFoodIntent`, `DailyIntents`, `TagLastNightIntent`, `FlowShortcuts`; `ShortcutWords`; `MealCard`) |
| Colours, type, panels, rings, charts and touch reading, wording, motion, vibrations, share picture | `Features/Design/` (`Theme`, `Tone`, `Panel`, `Ring`, `Charts`, `ChartReading`, `ZoneStack`, `ShareCard`, `Format`, `MotionNumber`, `Haptics`) |
| What each page's explanation says, and the line and sheet that show it; a note that opens something | `Features/Design/` (`HowItWorks`, `HowLink`; `NoteRow`) |
| The toast with Undo, a row with +, a − or + button, chips that wrap | `Features/Design/` (`UndoToast`, `AddRow`, `StepButton`, `ChipRow`) |
| Text size, rows that stack at large sizes | `Features/Design/TextSize.swift` |
| The day control and its month; the usual range and the charts that show it | `Features/Design/` (`DayControl`, `MonthGrid`; `UsualRange`, `UsualChart`, `WeekChart`) |
| Tabs, the running session full screen and above the tab bar, which page a tab tap shows | `Features/Root/` (`RootView`, `AppTab`, `LiveSession`, `SessionAccessory`, `TabPages`) |
| A screen: its pure model and its view | `Features/<Screen>/<Screen>Model.swift`, `<Screen>View.swift` (Recovery, Strain, Sleep with `SleepTimeline`, `NightHeartPanel`, `OwedSleepPanel`, Food, Body, Trends with `ScoreMonth*`, `MonthReview*`, `YearReview*`, How you felt (`MoodDays`, `MoodPanel`); Train's switch `TrainView`, Workouts with `StrainWeeks`, its detail page and `RecentWorkouts`) |
| Today's parts | `Features/Today/` (`TodayView` with its read-only panels `TodayViewPanels`; `TodaySentence`, `ScoreSummary`, `ScoreWeek`, `ScoreCharts`, `TodayNext`, `TodayPlan*`, `FoodHeadline`, `FuelLine`, `WeekLine`, `WeekView`, `WeekReview`, `StreaksModel`; `MorningWeightPanel`, `WeightStepper`; `WayBack`, `WayBackCard`; `BedtimeCard`; `MorningNote*`; `FeltLine`) |
| Food tab and its ring and week (`FoodView`, `FoodViewPanels`); add-food sheet, its lists and barcode (`FoodAddView`, `FoodAddLists`, `FoodAddBarcode`), the goal, copying a meal or day, barcode and label cameras, calories burned (`CaloriesBurnedPanel`, `BurnedModel`), protein by meal (`ProteinMeals*`), the eating window (`EatingWindowPanel`), an amount and its picks, a meal to fill in, quick add (`QuickAddView`) | `Features/Food/` |
| A typed meal's words, rows, one food's sheet; a recipe's words, editor, portions, pot; the fridge | `Features/Food/` (`MealSentenceModel`, `MealSentenceRows`, `MealItemView`; `RecipeModel`, `RecipeEditorView`, `RecipePortionView`, `RecipeSheet`, `FridgePanel`) |
| Lift screens; the session, its rows and taps (`LiftSessionView`, `LiftSessionRows`, `LiftSessionActions`), wording (`LiftText`), rest alert, next set (`NextSetBlock`), bottom strip (`RestStrip`), rep range and muscles, muscle and strength lists | `Features/Lifts/` |
| Where weight is heading, in words | `Features/Body/BodyHeading.swift` |
| Body sheets and pages: weigh-in and list, tape, goal, progress camera and capture, photo compare, thumbnails | `Features/Body/` (`WeighIn*`, `MeasurementsView`, `BodyGoalView`, `ProgressCameraView`, `Photo*`) |
| Settings: wording, page, the export shared with the reminder; the CSV spreadsheet, zip and sheet | `Features/Settings/` (`Settings*`, `BackupExport`; `Spreadsheet*`), `App/ScreenDataSpreadsheet.swift` |
| Automatic backup's setup | `Features/Settings/AutoBackupView.swift` |
| A reminder's sheet and notifications; reminders that log | `Features/Settings/` (`ReminderView`, `ReminderAlerts`; `LogReminderPlan`, `LogReminders`) |
| Asking for Health access, and again for a type added since (Today, diagnostics) | `Health/HealthProbe.swift` |
| The diagnostic screen; its check that a planned workout reaches the Watch's Workout app; RMSSD against Apple's | `Probe/` (`ProbeView`; `PlannedWorkout`, `PlannedWorkoutProbe`; `RMSSDComparisonSection`), `Scores/RMSSDComparison.swift` |
| The widget signing probe, a separate app (todo.md 3.10) | `WidgetCheck/` (not in FlowState's scheme) |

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
- **Reminders:** a stopped automatic backup, else (without one) a backup over 14 days old or none since the
  first launch; the install ending today or tomorrow comes first. Each is a Today row ("Remind me
  tomorrow" puts it off) and one 9:00 notification (the 15th day; the day before the install ends), set
  at each opening. Permission is asked when the row is first opened.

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
[features.md](features.md#lifts) and [features.md](features.md#body).
