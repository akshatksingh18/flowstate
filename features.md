# Features

Accepted scope for the first daily-use build. All of it is built; its phone and Watch checks are in
[todo.md](todo.md).

## At launch

- **Today:** Recovery, Strain and Sleep at a glance, with heart rate, HRV, sleeping HR and steps
  from the Watch, plus food remaining for the day.
- **Recovery:** our own daily score from overnight HRV, resting heart rate, sleep, wrist
  temperature and respiratory rate against personal baselines. Each input and its effect is shown.
- **Strain:** our own day load from Watch heart rate and workouts.
- **Sleep:** Apple's stages and timing, our Sleep score, sleep need and consistency.
- **Workouts:** runs, walks and other sessions recorded with Apple's Workout app, imported with
  route, splits, heart rate and our analysis (pace, effort, personal bests).
- **Food diary:** meals, My foods, saved meals, macros and goals, barcode lookup, and a
  calories-burned/budget view. Logged food is written to Apple Health.
- **Lift log:** sets, reps and load against last time, a rest timer with an alert, the split's
  rotation and editor, records, and an optional strength workout in Apple Health
  ([Lifts](#lifts)).
- **Body and Progress:** weight (written to Apple Health; a smart scale's weights read from it), measurements, progress photos from
  FlowState's own camera, a body goal with a goal weight, rate and end date, and the Body page
  ([Body](#body)).
- **Trends:** each metric over 7 days, 30 days, 3 months and a year, against your usual range
  ([design.md](design.md#trends)). Steps also count the days at 7,000 or more, past which the risk of
  death fell little in a review of 57 studies
  ([Ding 2025](https://pubmed.ncbi.nlm.nih.gov/40713949/)); no daily target is set.
- **Settings** (Akshat's request), opened from Today: the week's first day (Monday by default),
  used by the calorie bank, Strain's week and Body's week blocks, the bank's spread, goals, sleep
  target, weight, tape, distance and energy units, the Health write switches, barcode lookup, reminders that log, a Face ID
  lock, encrypted backup and restore, a spreadsheet export, signing and diagnostics ([design.md](design.md#settings)).
  On iOS 27, Diagnostics lists our overnight RMSSD beside Apple's for 14 nights, with their median
  difference once 5 nights have both; no score reads Apple's.

## Added from the mockups

Accepted with the design ([design.md](design.md#look)); each is built with its
screen.

- **Today:** one sentence on how you are and what is next, for today or any earlier day; eaten against
  the goal, with calories burned so far and by midnight in words, and with a cut or bulk rate what to
  eat today for it (the midnight burn less the rate at 7,700 kcal per kg); the week's streaks and goals as bars
  (food logged, bedtime, lift sessions); records and milestones as rings (bests, distance and night
  goals) ([design.md](design.md#today)).
- **Strain:** this week's summed load against the 4-week weekly mean; steps by hour (Athlytic's),
  iPhone and Watch counted once, with the day's total and its busiest hour.
- **Workouts:** easy-run pace at the same heart rate, weekly, as a fitness trend.
- **Food:** protein left for dinner, with saved meals that fit.
- **Food and Today: weekly calorie bank** (Akshat's request). A Monday-to-Sunday budget, the sum
  of each day's goal; each finished day banks its goal minus what was eaten, and the days left
  share the bank evenly, never below BMR. A day with nothing logged neither banks nor spends; the
  bank never moves the daily goal. Beside it, the finished days' gap to calories burned,
  labelled, with a rough kg ([architecture.md](architecture.md#food)). Today's food card shows
  the bank and what is left.
- **Lifts:** the next planned session (last done, exercises, length); reps left, warm-ups and rep
  ranges; sets per muscle this week and strength over 8 weeks ([Lifts](#lifts)).
- **Energy v2** (Akshat's request): calories burned minute by minute, so far today and by midnight, its
  parts as a bar and rows, matched to the calories learned from food and weight, Apple's number beside
  ([scores.md](scores.md)). **Treadmill sessions** start on Lifts and stay in FlowState: walk, run or
  stair climber, each change of speed, incline, step rate or rails a new part (one within 30 s edits it),
  "Held the rails", under a minute not kept; a Watch workout over one gives it strain, not a row. Lift
  sessions show their calories as a range.
- **Body:** one line when a cut loses too fast or is low on protein or fibre
  ([scores.md](scores.md)).
- **Today:** reminders for a stopped automatic backup, else (without one) a backup over 14 days old or
  none since the first launch; the install ending today or tomorrow comes first. Each is a Today row
  ("Remind me tomorrow" puts it off) and one 9:00 notification (the 15th day; the day before the
  install ends), set at each opening; permission is asked when the row is first opened.
- **One tap, no taps:** the usual meal, the morning's weight, a dinner idea and an earlier day's food in one
  or two taps with Undo; −1 and +1 rep on the next set; a daily automatic backup; the icon's long press
  and Siri shortcuts ([design.md](design.md#one-tap)).
- **Food: a meal in one sentence**, typed, dictated or said to Siri, and **recipes**: cook once, log a
  portion, with the fridge counting what is left ([architecture.md](architecture.md#food)).
- **Body:** the scale's 7-day trend against the trend the food log and calories-burned estimate
  predict.
- **A weekly goal check-in** on Food, **swap an exercise for today** and **a note per exercise** in a
  lift session, and **waist to height** on Body ([scores.md](scores.md),
  [Lifts](#lifts)).
- **A gentle way back** on Today after a break from logging, a **Face ID lock** and a **CSV export**
  ([design.md](design.md#today), [design.md](design.md#settings)).
- **Lifts:** drop sets, supersets and shorter rest for small lifts; **Food:** a meal to fill in, offline
  USDA foods and a nutrition label scan ([architecture.md](architecture.md#food)).
- **Ease of use:** a running session full screen, a 20, 30 or 40 min short session, reminders
  that log a usual meal or a typed weight from the notification, last week in review, rest mode that
  pauses streaks, treadmill sessions among Workouts, and a Fitness page with cardio fitness and
  heart-rate recovery trends ([design.md](design.md#look), [design.md](design.md#workouts)).
- **From the Watch's data:** sleep regularity, the weekend shift and the day's daylight on Sleep, last night's vitals
  against your range on Recovery (a note on Today when 2 or more are out), the week's exercise minutes and
  strength days against WHO's advice and the next run's limit on Train, and a note after a run that jumps
  past your recent longest ([scores.md](scores.md), [design.md](design.md#sleep-and-recovery-pages)).
- **Polish:** touch-to-read charts, counting numbers, a run page with a pace-coloured route, Over
  the run, cadence and Apple's effort beside Strain, breathing disturbances on Sleep, walking heart rate
  on Fitness, Strain's headline against your usual day ([design.md](design.md#charts)).
- **Watch detail:** tonight's bedtime with a reminder, heart rate overnight, a lift session's heart,
  a workout's zone-coloured heart rate and recovery, cardio fitness for your age, a month of scores on
  Trends ([design.md](design.md#workouts), [scores.md](scores.md)).
- **Sleep and sharing:** where owed sleep comes from, a morning note only when last night was off, and sharing a
  run or lift session as an image ([design.md](design.md#sleep-and-recovery-pages)).
- **Reviews and running:** a month in review from Trends, easy and hard running over 4 weeks, protein by meal
  ([design.md](design.md#workouts), [scores.md](scores.md)).
- **Planning:** Today's plan from Recovery with a Strain to aim for, a year in review, this week's load on Workouts, the Food ring
  and Strain caption reworded ([design.md](design.md#today), [scores.md](scores.md)).
- **Week plan** (Akshat's request): lift and run weekdays, a run's minutes and place in Settings. Today
  says the day's plan and the week's count; a planned day that passed undone carries to the next free
  day, without comment (plans of when and where: a small effect, 0.31,
  [Bélanger-Gravel 2013](https://doi.org/10.1080/17437199.2011.560095)). Send puts the next 2 weeks'
  runs (up to 15) in the Watch's Workout app at 07:00 through WorkoutKit, replacing FlowState's earlier ones.
- **Widgets** (Akshat's request; the widgets IPA only, [setup.md](setup.md)): Today's scores, food left
  and the plan's line on the home screen (small, medium) and lock screen, after the app opens; a lift
  rest counts down on the lock screen and in the Dynamic Island, then says "Rest over".
- **Caffeine:** caffeine on foods, written to Apple Health, and the day's last caffeine against bedtime on
  Today's evening card ([design.md](design.md#food), [scores.md](scores.md)).
- **Night tags:** a Last night card on Today's morning to tap Alcohol (with drinks), Travel, Stress or
  your own, beside tags from your logs (late caffeine, a late meal, a late workout, Rest mode as Ill,
  an unpleasant mood logged in Health as Low mood, mindful sessions as Mindful);
  a Tags page from Trends with each tag's nights against the others over 90 days, and Recovery's tags;
  Siri's "Tag last night" tags it hands-free; the Tags page says what usually came with a tag and
  compares the tag without it once it can.
- **Mood:** State of Mind logs read from Apple Health (a new read permission): Today's Felt row with the
  day's latest log and its words, and the Low mood tag; nothing is inferred and no score uses it
  ([design.md](design.md#today), [scores.md](scores.md)). Trends adds How you felt, 30 days of moods
  as dots (round G 2A).
- **Eating window and the day after** (round G 1A, 3A): Food's day shows its first to last meal with
  the 7 days before's average, stated without a target; each tag on the Tags page adds the next day's
  Strain and calories eaten ([design.md](design.md#food), [scores.md](scores.md)).
- **Mindful and water** (round H 1B, 2A; new Health permissions): mindful sessions from any app are
  read, and 5 min or more the day before tags a night Mindful, compared like the other tags; Food's
  Water panel adds 250 or 500 ml (8 or 16 fl oz with miles) with Undo, written to Health as water
  under Food's write switch, and counts other apps' water; no target ([design.md](design.md#food),
  [scores.md](scores.md)).
- **Heart alerts** (B4 option A, a new read permission): Apple Watch's high, low and irregular rhythm
  notifications from Health, as a line in Recovery's card on Today and under the score on its page,
  on the day they came (asleep, the morning that night ended); a tap explains them and opens Health.
  No score uses them, and no alert is never read as all clear ([design.md](design.md#today)).
- **Quick add** (MacroFactor's and MyFitnessPal's, [ROADMAP.md](ROADMAP.md)): calories, and protein, carbs
  and fat if known, logged to a meal without making a food, also from a number typed in the search;
  written to Health like any entry. **Favorites:** starred foods at the top of the add sheet
  ([design.md](design.md#food)).
- **Problem reports:** crashes and freezes Apple reports to FlowState on the phone, listed in Settings,
  with a note on Today after a crash; nothing leaves the phone unless shared ([design.md](design.md#settings)).
- **What's new** (B, [mockups/whats-new.html](mockups/whats-new.html)): after an update to a build with
  news, one row on Today opens that build's changes in plain words, newest first, with every skipped
  build's too; never on a first install, and hidden once read or dismissed. The words live in the app.
  Tags stay in FlowState: in the backup and the spreadsheet, never in Health, and nothing is inferred
  from body data ([design.md](design.md#today), [scores.md](scores.md)).

## Lifts

- **Between sessions:** the next workout in the split's order, when it was last done, its
  exercises, its length (40 s per planned set plus rest) and this morning's Recovery; the week's
  sessions and sets against last week's same days; recent sessions; a treadmill session. Short on time
  (20, 30 or 40 min) keeps the first exercises at 2 sets each and skips the rest.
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
- **Sets left:** one button logs the planned sets left at the shown load and reps, for sets done as
  planned but not logged one by one (Bevel's autofill).
- **Drop sets:** Log and drop opens a set about 20% lighter with no rest; it counts in the week's sets,
  never in a comparison or record.
- **Supersets:** two paired exercises alternate with no rest between, then the longer rest; volume and
  gains hold in less time ([2025](https://doi.org/10.1007/s40279-025-02176-8)).
- **Warm-ups:** a tap on the next set's number makes it a warm-up. They are kept and compared with
  last time's, start no rest, and count in no total, record or estimate. With none last time, the
  first two offer 6 reps at 40% and 80% of the load the exercise would start at (the bar counted
  for plates per side; none for added weight), as in a bench press study
  ([Ribeiro 2020](https://pubmed.ncbi.nlm.nih.gov/32971729/)).
- **Rep range:** an exercise may aim for one. Every planned set at its top, on the heaviest load, says
  to go up one step next time. Reps come first (MacroFactor's): the first set offers last time's load
  with one more rep, up to the top, then the next load at the bottom; its footer names last time's
  reps beside the one more.
- **A stall:** before an exercise's first set, its footer says when its last three sessions beat none
  of the earlier ones (Hevy's reminder), with no advice.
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
- **Body fat:** read live from a smart scale in Apple Health, never stored or written. With 4
  readings over 3 weeks in the last 12, a panel after the weekly change says the first readings'
  average against the last (the first and last two weeks, or a third of the span); a change under
  0.5 points is level. Its footer says a scale can miss fat mass by 2–4 kg
  ([JMIR 2021](https://mhealth.jmir.org/2021/4/e22487)).
- **Blood pressure:** a cuff's readings in Apple Health, read live and never stored. A panel after
  body fat shows the last 4 weeks' average in the AHA/ACC categories (from readings on 2 days;
  [2025 guideline](https://doi.org/10.1161/CIR.0000000000001356)) and the latest reading; its footer
  says each kg lost lowered the top number by about 1 mmHg
  ([Neter 2003](https://doi.org/10.1161/01.HYP.0000094221.86888.AE)).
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
- **Keeping it off:** maintaining straight after a cut, the hero's last line compares today's 7-day
  mean with the one the cut ended on: within 1.4 kg (3 lb) it says so; from 1.4 kg up, a word; from
  2.3 kg (5 lb), where the STOP Regain trial's dieters acted
  ([Wing 2006](https://doi.org/10.1056/NEJMoa061883); zones per
  [NBC News](https://www.nbcnews.com/news/amp/wbna15234322)). It promises nothing: weighing support
  alone has not always helped.
- **Scale against the food log:** over the last four finished weeks, the days with food logged
  and a calories-burned estimate (at least seven) predict a weekly change at 7,700 kcal per kg
  ([architecture.md](architecture.md#food) explains why it is rough), shown beside the scale's 4-week trend.

## Not at launch

- Pushups (Akshat left it out).
- An own Apple Watch app.
- Phone-side GPS run recording and voice cues: the Workout app replaces them.
- Importing any WHOOP history.
- The WHOOP band.
- Mockup ideas left out: a bedtime target (removed from WHOOP at Akshat's request), bench
  sessions by recovery and bedtime-to-HRV pairs (too few samples to mean much).

## Open scope questions

See [todo.md](todo.md#open-decisions).
