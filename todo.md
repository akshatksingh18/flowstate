# FlowState open work

Phases run in order; each ends at a gate Akshat confirms. Open work only: a finished item is
deleted (Git keeps it) once its result is in its owning doc.

## 1. HealthKit sideload probe (gate open, waits on the Watch)

The make-or-break check. Apple's supported-capabilities table lists HealthKit for the free Apple
Developer membership; the question is which free signer enables it on the App ID.

- [ ] Rest of the gate: Watch heart rate, HRV, resting HR, sleep and workouts read (all showed
  No data on first run); background wakes rise (0 so far).
- [ ] With the Watch: the first 35-day sync (a few hundred thousand samples) finishes, shows today
  early and carries on after the app is closed midway (covered by tests only in build 22).
- [ ] Build 17 or later, installed over build 16, keeps its data (build 1's did not reach 16); its
  store upgrade passes in CI.
- [ ] If the gate still fails: the paid Apple Developer Program (one-year profiles), bought by
  Akshat.

## 2. Foundations (alongside the phase 1 gate)

- [ ] With the Watch: real nights fill the daily inputs; sleep totals match Apple's Health app
  and overnight RMSSD is plausible next to Apple's SDNN.
- [ ] With the Watch: how often a Series 12 records HRV and heart rate at rest; background delivery
  frequency on the real phone; SpO2 and wrist temperature availability on Akshat's watch;
  whether Apple's RMSSD (iOS and watchOS 27) fills on real nights and agrees with ours (3.9), then
  whether Recovery switches to it (item 15 in [research/enhancements.md](research/enhancements.md)).

## 3. Features: the walkthrough on the phone and with the Watch

Use the candidate in setup.md. Section 3.9 needs several nights of real Watch data. Where each
screen's facts live: [design.md](design.md), [features.md](features.md).

- [ ] Repeat the [experience review](research/experience-review.md#review-the-native-app)
  at larger text sizes and with VoiceOver. Check the next day after one task, cancel a
  schedule conflict, resume mid-set and confirm a draft from yesterday exactly once.
  Compare actual widgets and reminders after Quiet mode changes. Check missing days
  and chart selection after a paired replay.
- [ ] Check Pause from each tab and Siri, exit without saving,
  lock the note editor, search and delete a note, and verify Gentle mode across reminders,
  widgets, shortcuts and day changes. Check Finish by with both equipment options.
- [ ] Check day modes over midnight, meal edits and undo, partial logs, deferred supersets
  across relaunch, rest alerts, weekly answers and Settings search at large text.
- [ ] Fix singular counts in Your week and check the light label on the Review portions save button.

### 3.1 Install and Health permissions

- [ ] Health's prompt: allow Caffeine. Today's note: allow the new types (daylight, breathing,
  walking heart rate, effort), State of Mind, mindful sessions and water.
- [ ] Switch tabs while reading a chart, return to it, then reselect to go home. Verify Log dates across midnight.
- [ ] Check first launch without a Watch, Quiet mode on summaries, widgets and reminders,
  large text, VoiceOver and Reduced Motion. Confirm alerts stay reachable.
- [ ] Move and shorten one session, check the Watch schedule and next week's recurring plan.
- [ ] Preview the budget, log and undo dinner, check incomplete energy and compare Journal with Food.
- [ ] Compare two days from waking, verify Body photos stay private and check missing nights and weekly pairs.
- [ ] Preview an encrypted test backup, cancel and verify the store is unchanged.

### 3.2 Today

- [ ] After installing over build 16, Today shows What's new once; its sheet reads well, and after
  Done or ✕ it stays gone through a relaunch.
- [ ] The morning note on an off night, and none on an ordinary one.
- [ ] At phone text size and with larger text, read the overview, open each score, then check
  Health on a low morning. Check the sleep comparison and Journal after a break.
- [ ] Try Log food, Weigh in, Lifts and Resume. Verify an earlier day keeps its own food log.
- [ ] Check Journal, Health and Week on Today, duration bars on Train, Meals and Nutrition on
  Food, the three Body views and weekly averages opening their charts on Trends.
- [ ] Tag last night on real mornings: taps, drinks, Undo, a tag of your own, a dropped late meal.
- [ ] The meal to fill in from Today's usual row; reading a chart by touch.
- [ ] Tonight's bedtime reminder arrives.
- [ ] After a Watch night: overnight heart rate against Health's heart-rate chart, and breathing
  disturbances against Health's Sleep.
- [ ] Heart alerts (build 62): Today's note asks to read Apple's high, low and irregular rhythm
  alerts; after a real alert, Recovery shows its line on the right morning and the sheet's Open
  Health works.
- [ ] Quick add (build 63): calories with and without macros log into the chosen meal, show in
  Health's nutrition, and edit and delete like a food.
- [ ] Favorites (build 64): a starred food leads the add sheet; "450 kcal" typed in search offers a
  quick add; Add again today copies an entry.
- [ ] Strain to aim for and sets left (build 65): Score details shows a Strain range once 14 days
  are scored; a session's Log the sets left logs them as shown.
- [ ] Steps by hour and one more rep (build 66): Strain's bars add up to Today's steps; a lift with
  a rep range offers last time's load with one more rep, then the next load once every set reached
  the top.
- [ ] Stall and one more rep, said (build 67): an exercise whose last 3 sessions beat no earlier
  best says so before its first set; a first set offering one more rep says last time's reps.
- [ ] Body fat (build 68): Health asks to read body fat; with a smart scale's readings over 3 weeks,
  Body shows the Body fat panel with the scale's name; with none, no panel.
- [ ] Keeping it off (build 69): after a cut, a maintain goal makes Body's hero say how far the
  7-day mean is from where the cut ended.
- [ ] Warm-up ramp (build 70): marking a warm-up on an exercise with none last time offers 6 reps at
  40%, then 80% of its load, and the footer says so.
- [ ] Steps at 7,000 (build 71): Trends' Steps footer counts the days at 7,000 or more against
  Health's daily steps.
- [ ] Weekend shift (build 72): after 4 weeks of nights, Sleep's Sleep times panel says how much
  later weekend nights sit, matching the chart.
- [ ] What to eat today and blood pressure (build 73): with a cut rate set, Today's Food says what
  to eat today and it moves after a workout; Health asks once for blood pressure, and a cuff's
  readings show on Body with the app's name.
- [ ] Week plan (build 74): set lift and run days in Settings; Today names the day; Send asks once,
  the runs appear on the Watch under Workout → Scheduled at 07:00, and Remove takes them off.
- [ ] Lift library (build 77): Split → Upper/Lower, 5 days → Add sets Sun, Mon, Wed, Thu and Fri and
  the five workouts; rest past zero turns yellow and counts up; Train → Exercises opens a page with
  its chart, and Merge into… joins a misspelt name's sessions.
- [ ] Launch (build 79): FlowState opens to the Face ID lock, then Today, within a few seconds, cold
  and from the app switcher.
- [ ] Export the WHOOP database to Files. Settings → Backup and transfer → Import
  foods from WHOOP shows the right count and skips; after Add, the foods are in My foods with their
  macros, a scanned
  one is found by its barcode, and a second import adds nothing.
- [ ] WHOOP units (build 81): after the import, a sausage reads about 110 kcal per link (71 g) and
  logs as "1 link · 71 g"; whey switches between grams and scoops; What's left fills today's
  calories. Tap + and cancel before logging. Enter a custom weight, edit a saved label's serving,
  and confirm a counted serving and a saved meal with a changed amount.
- [ ] Build 81: Today's bell lists a reminder after it is sent and loses its dot once opened;
  Recovery shows What stood out; Food's week strip and month mark food days; a streak survives one
  missed day.

### 3.3 Food

- [ ] A meal copied, and a meal dictated.
- [ ] A barcode scan and lookup; a label scan of a real European and a real US label.
- [ ] The weekly check-in's Use and Undo.
- [ ] The eating window on real days; calories so far against Apple's on a real day.
- [ ] Water's buttons, Undo and a delete reach Health, with another app's water counted.

### 3.4 Train, lifts and runs

- [ ] A lift session logged with the number bar: a drop set, a superset's rest, a swap mid-session and
  its Undo, an exercise note.
- [ ] The rest alert with the screen locked; a session hidden and reopened from the tab bar.
- [ ] The session saved to Health as a strength workout; its calories, and its heart against
  Health's heart-rate chart.
- [ ] A run and a lift session shared to Photos.
- [ ] A treadmill walk logged beside the Watch's Indoor Walk.
- [ ] The run page on a real outdoor run: route colours, effort after rating it on the Watch.
- [ ] With the Watch: a real run's splits, zones and route match Apple's Fitness app.
- [ ] Easy and hard after real runs; Fitness against Health's cardio fitness, and its walking heart rate.

### 3.5 Body

- [ ] A weigh-in and its correction reach Health; a smart scale's weigh-in shows in Weigh-ins with
  its app, and FlowState's own weigh-ins don't show twice.
- [ ] The camera's outline lines up, the timer, a photo saved without metadata and absent from the
  photo library.
- [ ] The waist line with Health's height.

### 3.6 Trends, Tags and moods

- [ ] Last month's review against Health and the lift log.
- [ ] Log a mood in Health, then Today's Mood row shows it; an unpleasant day's mood shows Low mood on the next
  morning's card.
- [ ] How you felt on Trends after a few mood logs.
- [ ] A Mindfulness sit shows Mindful on the next morning's card.

### 3.7 Settings, backup and problem reports

- [ ] Export a backup to Files and restore it into the app; the CSV zip opened in Numbers.
- [ ] Automatic backup's folder still works after a relaunch and a re-install.
- [ ] The lock after a minute away and in the app switcher.
- [ ] The Health switches stop and resume writes.
- [ ] A reminder's notification at 9:00, and its permission question.
- [ ] App status → Diagnostics → Planned workouts: allowed? "FlowState test" in the Watch's Workout app tomorrow
  at 07:00? Removed by Remove? (decides item 23 in [research/enhancements.md](research/enhancements.md))
- [ ] A problem report arrives after a relaunch (a freeze, or a crash if one happens), with Today's
  note, Share and Dismiss.

### 3.8 Siri, shortcuts and the lock screen (under free signing)

- [ ] From the lock screen: a meal reminder's Log it, and a typed weight.
- [ ] The icon's long press, and the usual meal from the Action button.
- [ ] Each Siri phrase; Log food with a known and an unknown food; "Tag last night Alcohol" with its
  drinks and a tag of your own.

### 3.9 With the Watch, over days of real nights

- [ ] A night slept in another time zone stays on the morning it ended (it needs Health's time zone
  on the Watch's sleep samples; without one, the phone's zone is used).
- [ ] The scores' waiting states clear on schedule (14 nights, 7 quiet days) and the 10 min
  heart-rate cover holds on Akshat's Watch.
- [ ] The four screens read right on the phone (rings, charts, waiting states).
- [ ] Regularity, vitals ranges, exercise minutes and daylight against Apple's Health and Vitals apps
  over two weeks of real nights.
- [ ] The Tags page once 5 tagged nights exist, checked against Recovery, and its companions and
  next-day rows on real nights.
- [ ] With the phone on iOS 27 and the Watch on watchOS 27, after allowing Today's new Health types:
  Diagnostics shows Apple's RMSSD beside ours for real nights, and the median difference after 5.
- [ ] Read `physicalEffort` and flights climbed against the 1.3 awake factor
  ([calories.md](calories.md)); read and add nothing until compared on real days.

### 3.10 Widgets: does a free-signed FlowState carry them?

The widgets IPA (from build 74) is FlowState with its widget extension (setup.md); it installs over FlowState and
keeps the data, and adds 1 of the 10 App IDs a week.

- [ ] Back up first (Settings → Backup and transfer). From `flowstate-ipa-<run>`, check
  `FlowState-widgets-<version>-<build>-<commit>.ipa` against `SHA256SUMS` and install it in Impactor.
- [ ] Open FlowState once. Home screen: add FlowState's Today widget (small or medium); lock screen:
  the rectangular or circular one. They show today's scores, food left and the week plan's line.
- [ ] In a lift session, log a set and lock the phone: the rest counts down on the lock screen and
  in the Dynamic Island, "Rest over" at the end; finishing the session removes it.
- [ ] Failure: record Impactor's error ("maximum number of apps" means the extension counts as an
  app), then install the plain `FlowState-…` IPA over it; the data stays. Widget Check below then
  narrows down which part fails.

Widget Check is a separate test app (`com.akshat.personal.widgetcheck` plus `.widget`): it never
replaces FlowState and holds no data.

- [ ] Before: it needs one of the three free app slots and 2 of the 10 App IDs a week. If FlowState,
  WHOOP and another sideloaded app fill the slots, decide which one to remove; never FlowState.
- [ ] Install: from the `probe/widget` run of the iOS workflow, download
  `flowstate-widget-check-<run>`, check `FlowState-widget-check.ipa` against `SHA256SUMS`, and
  install it in Impactor with the same Apple ID and default options (Mode Install).
- [ ] Open Widget Check. Signing lists the App Groups granted (expected
  `group.com.akshat.personal.widgetcheck.<team>` and two longer ones); Shared reads "Wrote <time>".
- [ ] Home screen: long press, Edit, Add Widget, search Widget Check, add the small "FlowState widget
  check". Lock screen: long press, Customize, Lock Screen, add the rectangular one under the clock.
  Each shows "FlowState widget check", today's date and "App wrote <time>"; tap Write again in the
  app and the time follows.
- [ ] In the app, Start a 2-minute rest timer and lock the phone: it counts down on the lock screen
  and in the Dynamic Island; End removes it.
- [ ] Success: the widget and its date show (extensions sign), "App wrote" shows (App Groups work),
  the timer shows (Live Activities work). Failure: record Impactor's error ("maximum number of apps
  for free development profiles" means the extension counts as an app), a widget missing from the
  gallery, or the line "No shared data: …". Then FlowState and WHOOP still open.
- [ ] Remove: long press the Widget Check icon, Remove App, Delete App; its widgets go with it. Its
  App IDs expire by themselves after 7 days.

## 4. Daily use

- [ ] Phone checks per feature, the seven-day refresh, restore from export, then WHOOP's slot is
  formally retired (its IPA stays cached).

## Open decisions

- None.
