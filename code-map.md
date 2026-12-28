# Code map

Where each change goes, folder by folder in the order dependencies point (the decisions behind the
code: [architecture.md](architecture.md)).

Dependencies point down: screens (`Features/`) and `Shortcuts/` → `Food/`, `Lifts/`, `Body/`, `Workouts/`, `Tags/`, `Scores/` → `Health/`, `Store/` →
Foundation. In each domain, `*Models.swift` holds the values, `*Log.swift` the stored operations
and their rules, `*Progress.swift` the pure analysis. An area's tests are in
`Tests/<Area>Tests.swift`. Cross-tab cases live in `Tests/SagePlanTests.swift`, `Tests/ExperienceTests.swift` and `Tests/EverydayFlowTests.swift`.

`Widgets/` sits beside the screens: `WidgetShare` reads Today's model and the lift session starts
`RestActivity`. `Widgets/Shared/` imports only Foundation, ActivityKit and AppIntents and is compiled into the
widget extension too. Paths below are under `FlowState/` unless they start with another top-level
folder.

## App and Store

| To change | Go to (`FlowState/`) |
|---|---|
| Launch, the one container (built before any scene), foreground refresh; the Face ID lock and cover | `App/` (`FlowStateApp`, `AppLock`), `Features/Root/LockCover.swift` |
| Screenshot matrix, simulator recovery and capture checks | `.github/workflows/ios.yml`, `scripts/screenshots.sh`, `scripts/check-screenshots.sh` |
| Windows offline plain-IPA signing, expiry check and device install | `scripts/install-flowstate.py`, `scripts/install-flowstate.cmd`, `scripts/test-install-flowstate.py` |
| Debug-only demo launch for CI screenshots (no HealthKit) | `App/DemoMode.swift` (its switches), `DemoData.swift`, `DemoTags.swift`, `DemoProblems.swift`, `DemoMoods.swift` (and mindful minutes), `DemoWater.swift`, `DemoFitness.swift`, `Features/Root/DemoPage.swift` |
| Owned data the screens read; the preferences (week start, sleep target, bank spread, units, Health switches, rest mode, reminders); export and restore; the Body page's data | `App/ScreenData.swift`, `ScreenDataBody.swift`, `Store/Preferences.swift`, `Store/Units.swift` |
| One-tap saves and undo, Today's inputs and way back | `App/ScreenDataTaps.swift` |
| Logging a sentence, recipes and the fridge's data | `App/ScreenDataMeals.swift`, `Food/SentenceLog.swift` |
| Schema versions and migrations | `Store/Schema.swift` |
| Saving and loading owned values; a new owned kind | `Store/RecordStore.swift` (a new kind is a `StoredValue` struct, no schema change) |
| Journal data, per-day notes, search, Pause and Gentle mode | `Store/PersonalNote.swift`, `App/ScreenDataTaps.swift`, `Features/Today/PersonalNotesView.swift`, `Features/Today/MomentView.swift`, `Store/Preferences.swift` |
| Stored daily digests; other apps' weights | `Store/SummaryStore.swift`, `HealthWeights.swift` |
| Export and restore, encryption | `Store/Backup.swift`, `BackupCrypto.swift` |
| The automatic backup: when it is due and what it keeps, the folder it writes to, its password in the Keychain | `Store/` (`AutoBackupState`, `AutoBackupFolder`, `AutoBackup`, `Keychain`) |
| What is reminded of and when: an old or stopped backup, the install's end | `Store/Reminder.swift` |
| Problem reports: kept files and the tab on screen; MetricKit's hand-over; the list, words and Today's note | `Store/ProblemLog.swift`, `App/ProblemReceiver.swift`, `Features/Settings/` (`ProblemReportsView`, `ProblemWords`), `Features/Today/ProblemNoteCard.swift` |

## Health

| To change | Go to (`FlowState/`) |
|---|---|
| Which Health types are read, written or observed | `Health/HealthCatalog.swift` |
| One day's raw Health values | `Health/HealthReader.swift` |
| A failed Health read in plain words | `Health/HealthProblem.swift` |
| Observers, anchors, which days recompute | `Health/HealthSync.swift`, `SyncState.swift`, `HealthChanges.swift`, `Scores/AffectedDays.swift` |
| Samples as plain values, Apple's merged samples | `Health/HealthSamples.swift` |
| What an owned value writes to Health, tombstones | `Health/HealthWritable.swift` |
| How and when writes reach Health | `Health/HealthWriteBack.swift` |
| Saving a lift session to Health as a strength workout | `Health/LiftHealthWriter.swift` |
| Samples read when a page opens: one workout's; heart rate over a night or lift session | `Health/WorkoutDetailReader.swift`, `HeartRateReader.swift` |
| Asking for Health access, and again for a type added since (Today, diagnostics) | `Health/HealthProbe.swift` |
| The week plan's runs sent to the Watch's Workout app (WorkoutKit) | `Health/WatchRuns.swift` |

## Scores

| To change | Go to (`FlowState/`) |
|---|---|
| Sleep nights, RMSSD, waking heart-rate minutes, the daily digest, logged moods | `Scores/SleepNights.swift`, `HeartRateVariability.swift`, `HeartRateMinutes.swift`, `DailyInputs.swift`, `MoodLog.swift`, `HeartAlert.swift` (Watch alerts, their day) |
| Baselines, the score history, age/sex/height | `Scores/Baseline.swift`, `Statistics.swift`, `ScoreHistory.swift`, `ScoreOutcome.swift`, `Profile.swift` |
| Recovery, Strain, Sleep; sleep regularity, the weekend shift, vitals, tonight's bedtime, the night's heart rate | `Scores/` (`Recovery`, `Strain`, `SleepScore`, `SleepRegularity`, `WeekendShift`, `Vitals`, `BedtimePlan`, `NightHeart`) |
| Calories burned (Energy v2), learned calories | `Scores/Energy.swift`, `LearnedMaintenance.swift`, `Lifts/LiftEnergy.swift`, `Workouts/Treadmill.swift`, `App/ScreenDataEnergy.swift` (digestion: `Food/Nutrients`) |

## Food

| To change | Go to (`FlowState/`) |
|---|---|
| Foods, diary entries, saved meals, goals, nutrient totals | `Food/FoodModels.swift`, `Nutrients.swift`, `FoodLog.swift` |
| Food's week strip (days marked logged or not) and its month | `Features/Food/FoodWeekStrip.swift`, `Features/Design/DayControl.swift` (`MonthView`) |
| What stood out on Recovery: the last 30 nights' vitals runs, busy nights and heart alerts | `Features/Recovery/StoodOut.swift`, `Features/Recovery/RecoveryView.swift` |
| Notifications sent in the last 90 days: the log every notification goes through, the page and Today's bell | `Store/SentNotifications.swift`, `Features/Today/NotificationsView.swift`, `Features/Today/TodayView.swift` |
| A food's own units (scoop, link) and the amount that uses up the calories left | `Food/OwnUnits.swift`, `Features/Food/FoodAmountView.swift`, `Features/Food/FoodEditorView.swift` |
| Food label serving conversion, form numbers and unknown nutrients, the macro check, quick add and the add-food list | `Food/FoodForm.swift`, `QuickAddForm.swift`, `FoodPicker.swift` |
| The usual meal; a meal to fill in and its list | `Food/UsualMeal.swift`, `MealFill.swift` |
| A meal as one sentence: its words and amounts, which foods they mean, your own words for a food | `Food/` (`MealWords`, `MealSentence`, `MealDraft`, `FoodWord`) |
| A recipe, its pot and saving it | `Food/Recipe.swift`, `RecipeLog.swift` |
| Barcode lookup and its gates; bundled USDA foods; a label's text read | `Food/OpenFoodFacts.swift`, `USDAFoods.swift` and `.json`, `LabelReader.swift` |
| Saved foods from a WHOOP database export: the file read, the foods and what is skipped, the Settings sheet | `Store/WhoopFoodFile.swift`, `Food/WhoopFoods.swift`, `Features/Settings/WhoopFoodsView.swift`, `App/ScreenDataMeals.swift` |
| The weekly calorie bank | `Food/CalorieBank.swift` |
| Weekly goal check-in: rules, Use and Undo, words, card | `Food/GoalCheckIn`, `App/ScreenDataCheckIn`, `Features/Food/` (`CheckInWords`, `CheckInPanel`) |
| A stretch of days' totals, and which look whole; a day's eating window and the week's average | `Food/FoodDays.swift`, `EatingWindow.swift` |
| Water: a drink, its buttons and day; saving it; the panel, other apps' water and its words | `Food/Water.swift`, `WaterLog.swift`, `App/ScreenDataWater.swift`, `Features/Food/WaterPanel.swift` |

## Lifts

Routine time estimates live in `Lifts/RoutineTiming.swift`. The shared `SessionChoice` in `Lifts/LiftPlan.swift` applies them to previews.

| To change | Go to (`FlowState/`) |
|---|---|
| Splits, workouts, sets; supersets | `Lifts/LiftModels.swift`, `LiftSplit.swift`, `LiftLog.swift`, `Superset.swift` |
| Starter split templates and their page | `Lifts/StarterSplit.swift`, `Features/Lifts/StarterSplitView.swift` |
| The exercise library, an exercise's page, merging two names of one exercise | `Lifts/LiftLibrary.swift`, `LiftMerge.swift`; `Features/Lifts/` (`ExerciseLibraryView`, `ExercisePageView`, `MergeExerciseView`) |
| Best set, trend, records; a barbell's plates | `Lifts/LiftProgress.swift`, `LiftPlates.swift` |
| Reps for each side; the plates and steps you have, and the loads they make; ways past a stall | `Lifts/SideReps.swift`, `LiftGear.swift` (Settings: `Features/Settings/LiftGearPanel.swift`), `StallHelp.swift` |
| Rep ranges and when to go up | `Lifts/RepRange.swift` |
| Swap for today; exercise notes | `Lifts/LiftSwap.swift`, `ExerciseNote.swift`; `Features/Lifts/` (`SwapExerciseView`, `ExerciseNoteView`) |
| Muscles, which an exercise works, the week's sets for each; the 8-week strength line | `Lifts/Muscle.swift`, `MuscleWeek.swift`, `StrengthTrend.swift` |
| The split's rotation, session length, short sessions, planned sets and rest, the next set's suggestion, the week's count | `Lifts/LiftPlan.swift` |
| Correcting a finished session, logging a past one | `Lifts/SessionEdit.swift`, `Features/Lifts/SessionEditView.swift` |
| Deferred exercises, skip remaining and estimated finish | `Lifts/SessionQueue.swift` |

## Body

| To change | Go to (`FlowState/`) |
|---|---|
| Weight, measurements, photos, goal phases | `Body/BodyModels.swift`, `BodyLog.swift` |
| Seven-day mean, week blocks, change, phase in force; the 4-week trend, the goal's target line, the scale against the food log, the weigh-in list, photo sets | `Body/BodyProgress.swift` |
| The one thing said about a cut | `Body/CutCheck.swift` |
| Today's weight against where the cut ended (its words: `Features/Body/BodyHeading.swift`) | `Body/KeepItOff.swift` |
| Body fat's 12-week trend (its words: `Features/Body/BodyHeading.swift`); blood pressure's 4 weeks (its panel: `Features/Body/BloodPressurePanel.swift`) | `Body/BodyFat.swift`, `BloodPressure.swift` |
| Waist to height (its line: `Features/Body/BodyModel.swift`) | `Body/WaistToHeight.swift` |
| Whether Today asks for the morning's weight | `Body/MorningWeight.swift` |
| Photo re-encoding, metadata stripping | `Body/ProgressPhotoEncoder.swift` |

## Workouts and Tags

| To change | Go to (`FlowState/`) |
|---|---|
| Splits, efforts, zones, pace at a heart rate; treadmill; Fitness; exercise minutes, run jumps, a run's trace, easy and hard, a lift's heart | `Workouts/` (`WorkoutModels`, `WorkoutProgress`, `TreadmillLog`, `Fitness`, `ActivityWeek`, `RunJump`, `RunTrace`, `RunIntensity`, `SessionHeart`), `Health/FitnessReader.swift`; `Features/Workouts/` (`Treadmill*`, `Fitness*`, `TrainingLoadPanels`, `RunPanels`) |
| The week plan: lift and run days, today's status, a missed day carried (Today's lines: `Features/Today/WeekPlanLine.swift`; Settings: `Features/Settings/WeekPlanPanel.swift`) | `Workouts/WeekPlan.swift` |
| Night tags: a night's record, the automatic rules, effects with their likely range; what the rules read and Undo | `Tags/` (`NightTags`, `TagLog`, `AutoTags`, `TagEffect`, `TagCompanions`), `App/ScreenDataTags.swift` |

## Shortcuts, widgets and diagnostics

| To change | Go to (`FlowState/`) |
|---|---|
| The icon's long press | `Shortcuts/` (`QuickAction` its items, `QuickActionItems` iOS's side, `LaunchRequest` what it opens) |
| Siri and Shortcuts: what each does, what it says, its card | `Shortcuts/` (`LogUsualMealIntent`, `LogFoodIntent`, `DailyIntents`, `TagLastNightIntent`, `FlowShortcuts`; `ShortcutWords`; `MealCard`) |
| Widgets and the lock-screen rest timer: the snapshot, App Group, words and Live Activity shared with the extension (`Widgets/Shared/`); writing Today for them (`Widgets/WidgetShare.swift`); starting the rest activity (`Widgets/RestActivity.swift`, from `RestAlerts`); its lock-screen buttons (`Widgets/Shared/RestIntents.swift`, answered by `RestAlerts`) | `Widgets/`; the extension `FlowStateWidget/` |
| The widget extension: the bundle and its colours, Today's widget in each size, the rest timer's Live Activity | `FlowStateWidget/` (`FlowStateWidgets`, `TodayWidget`, `RestLiveActivity`) |
| The diagnostic screen; its check that a planned workout reaches the Watch's Workout app; RMSSD against Apple's | `Probe/` (`ProbeView`; `PlannedWorkout`, `PlannedWorkoutProbe`; `RMSSDComparisonSection`), `Scores/RMSSDComparison.swift` |
| The phase 1 gate's record (first launch, background wakes); what the signer granted, from the provisioning profile | `Probe/ProbeLog.swift`, `ProvisioningProfile.swift` |
| The widget signing probe, a separate app (todo.md 3.10) | `WidgetCheck/` (not in FlowState's scheme) |

## Design system and tabs

| To change | Go to (`FlowState/`) |
|---|---|
| Colours, type, panels, rings, charts and touch reading, wording, motion, vibrations, share picture | `Features/Design/` (`Theme`, `Tone`, `Poster` (each area's colour and poster cards), `Panel`, `Ring`, `Charts`, `ChartReading`, `ZoneStack`, `ShareCard`, `Format`, `MotionNumber`, `Haptics`) |
| What each page's explanation says, and the line and sheet that show it; a note that opens something | `Features/Design/` (`HowItWorks`, `HowLink`; `NoteRow`) |
| The toast with Undo, a row with +, a − or + button, chips that wrap | `Features/Design/` (`UndoToast`, `AddRow`, `StepButton`, `ChipRow`, `DetailSection` (expandable rows)) |
| Text size, rows that stack at large sizes | `Features/Design/TextSize.swift` |
| The day control and its month; the usual range and the charts that show it | `Features/Design/` (`DayControl`, `MonthGrid`; `UsualRange`, `UsualChart`, `WeekChart`) |
| Tabs, the running session full screen and above the tab bar, which page a tab tap shows | `Features/Root/` (`RootView`, `AppTab`, `LiveSession`, `SessionAccessory`, `TabPages`, `QuickLog`) |

## Screens

- `Features/Today/DailyActions.swift` owns date navigation, first use, one-task days and why Today suggests its focus.
- `Features/Design/ChoiceRow.swift` is a row that opens a menu of choices.
- `Features/Design/TapArea.swift` gives text buttons a 44-point tap height.
- `Features/Design/SheetButton.swift` is a sheet's Save, Add or Export, dimmed while it can't be used.
- `Features/Design/KeepsTyping.swift` keeps a sheet's form open while it has unsaved changes.
- `Features/Design/ScrolledTitle.swift` owns the blurred bar and small title a tab shows once scrolled.
- `Features/Food/ServingText.swift` owns a food's serving line in the add lists.
- `Features/Workouts/RunPlanCard.swift` presents the same scheduled run in Today and Train.
- `Features/Design/NumberSource.swift` owns coverage and the source sheet.
- `Features/Settings/PrivacyPreview.swift` owns synthetic visibility examples and Body defaults.

| To change | Go to (`FlowState/`) |
|---|---|
| A screen: its pure model and its view | `Features/<Screen>/<Screen>Model.swift`, `<Screen>View.swift` (Recovery, Strain, Sleep with `SleepTimeline`, `NightHeartPanel`, `OwedSleepPanel`, Food, Body with `ProgressComparison`, Trends with `WeeklyInsight`, `NightObservation`, `ScoreMonth*`, `MonthReview*`, `YearReview*`, How you felt (`MoodDays`, `MoodPanel`); Train's switch `TrainView` and `Features/Lifts/SessionPlanView`, Workouts with `StrainWeeks`, its detail page and `RecentWorkouts`) |
| Today's parts | `Features/Today/` (`TodayView`, `DayFocus`, `DayOverview`, `DayReplay`, `TodayViewPanels`; `TodaySentence`, `ScoreSummary`, `ScoreWeek`, `ScoreCharts`, `TodayNext`, `TodayPlan*`, `TodayFoodPanel`, `FoodHeadline`, `FuelLine`, `WeekLine`, `WeekView`, `WeekReview`, `StreaksModel`; `MorningWeightPanel`, `WeightStepper`; `WayBack`, `WayBackCard`; `BedtimeCard`; `MorningNote*`; `FeltLine`) |
| A workout as a row on Today; the calorie bar and its words | `Features/Today/WorkoutLine.swift`, `FuelLineView.swift` |
| What's new: each build's changes; the build last seen, set at launch (none stored: an update if a sync ran before, else a first install); Today's row and its sheet | `Features/Today/WhatsNew.swift`, `WhatsNewRow.swift` |
| Heart alerts on Today and Recovery, their sheet and words | `Features/Recovery/` (`HeartAlertView`, `HeartAlertWords`) |
| Tags on screen: Today's Last night card, the Tags page, its words and dots (Recovery's card and line use them) | `Features/Today/` (`LastNightTags`, `LastNightCard`), `Features/Trends/` (`TagsView`, `TagWords`, `TagDots`, `TagCompanionPanel`) |
| Food tab, daily budget and week (`FoodView`, `FoodViewPanels`, `BudgetPreview`); add-food sheet, its lists, typed meal and barcode (`FoodAddView`, `FoodAddLists`, `FoodAddMeal`, `FoodAddBarcode`), the goal, copying a meal or day, barcode and label cameras, calories burned (`CaloriesBurnedPanel`, `BurnedModel`), protein by meal (`ProteinMeals*`), the eating window (`EatingWindowPanel`), an amount and its picks, a meal to fill in, quick add (`QuickAddView`) | `Features/Food/` |
| A typed meal's words, rows, one food's sheet; a recipe's words, editor, portions, pot; the fridge | `Features/Food/` (`DraftList`, `MealSentenceModel`, `MealSentenceRows`, `MealItemView`; `RecipeModel`, `RecipeEditorView`, `RecipePortionView`, `RecipeSheet`, `FridgePanel`) |
| Lift screens; the session, its rows and taps (`LiftSessionView`, `LiftSessionRows`, `LiftSessionActions`), wording (`LiftText`), rest alert, next set (`NextSetBlock`), bottom strip (`RestStrip`), rep range and muscles, muscle picture (`MuscleFigure`) and strength lists | `Features/Lifts/` |
| A lift session as a shared image | `Features/Lifts/LiftShare.swift` |
| Where weight is heading, in words | `Features/Body/BodyHeading.swift` |
| Body sheets and pages: weigh-in and list, tape and its sessions, goal, progress camera and capture, photo compare, thumbnails | `Features/Body/` (`WeighIn*`, `Measurement*`, `BodyGoalView`, `ProgressCameraView`, `Photo*`) |
| Settings: wording, page, the export shared with the reminder; the CSV spreadsheet, zip and sheet | `Features/Settings/` (`Settings*`, `BackupExport`; `Spreadsheet*`), `App/ScreenDataSpreadsheet.swift` |
| Automatic backup's setup | `Features/Settings/AutoBackupView.swift` |
| Searchable sections and restore form | `Features/Settings/SettingsGroup.swift`, `RestorePasswordView.swift` |
| Deleting a saved food or recipe | `Features/Food/DeleteFoodSection.swift` |
| Saving a logged meal under Saved meals | `Features/Food/SaveMealPrompt.swift` |
| Day selector and editable meal copies | `Features/Today/DayStyleMenu.swift`, `Features/Food/RepeatReview.swift` |
| Local questions and weekly summary | `Features/Trends/RecordAnswers.swift`, `FindAnswersView.swift` |
| Selected daily trend report and local preview, copy and save | `Features/Settings/HealthReport.swift`, `HealthReportView.swift` |
| A reminder's sheet and notifications; reminders that log | `Features/Settings/` (`ReminderView`, `ReminderAlerts`; `LogReminderPlan`, `LogReminders`) |
