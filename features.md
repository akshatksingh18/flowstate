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
  ([architecture.md](architecture.md#lifts)).
- **Body and Progress:** weight (written to Apple Health; a smart scale's weights read from it), measurements, progress photos from
  FlowState's own camera, a body goal with a goal weight, rate and end date, and the Body page
  ([architecture.md](architecture.md#body)).
- **Trends:** each metric over 7 days, 30 days, 3 months and a year, against your usual range
  ([design.md](design.md#trends)).
- **Settings** (Akshat's request), opened from Today: the week's first day (Monday by default),
  used by the calorie bank, Strain's week and Body's week blocks, the bank's spread, goals, sleep
  target, weight, tape, distance and energy units, the Health write switches, barcode lookup, reminders that log, a Face ID
  lock, encrypted backup and restore, a spreadsheet export, signing and diagnostics ([design.md](design.md#settings)).

## Added from the mockups

Accepted with the design ([design.md](design.md#look)); each is built with its
screen.

- **Today:** one sentence on how you are and what is next, for today or any earlier day; eaten against
  the goal, with calories burned so far and by midnight in words; the week's streaks and goals as bars
  (food logged, bedtime, lift sessions); records and milestones as rings (bests, distance and night
  goals) ([design.md](design.md#today)).
- **Strain:** this week's summed load against the 4-week weekly mean.
- **Workouts:** easy-run pace at the same heart rate, weekly, as a fitness trend.
- **Food:** protein left for dinner, with saved meals that fit.
- **Food and Today: weekly calorie bank** (Akshat's request). A Monday-to-Sunday budget, the sum
  of each day's goal; each finished day banks its goal minus what was eaten, and the days left
  share the bank evenly, never below BMR. A day with nothing logged neither banks nor spends; the
  bank never moves the daily goal. Beside it, the finished days' gap to calories burned,
  labelled, with a rough kg ([architecture.md](architecture.md#food)). Today's food card shows
  the bank and what is left.
- **Lifts:** the next planned session (last done, exercises, length); reps left, warm-ups and rep
  ranges; sets per muscle this week and strength over 8 weeks ([architecture.md](architecture.md#lifts)).
- **Energy v2** (Akshat's request): calories burned minute by minute, so far today and by midnight, its
  parts as a bar and rows, matched to the calories learned from food and weight, Apple's number beside
  ([scores.md](scores.md)). **Treadmill sessions** start on Lifts and stay in FlowState: walk, run or
  stair climber, each change of speed, incline, step rate or rails a new part (one within 30 s edits it),
  "Held the rails", under a minute not kept; a Watch workout over one gives it strain, not a row. Lift
  sessions show their calories as a range.
- **Body:** one line when a cut loses too fast or is low on protein or fibre
  ([scores.md](scores.md)).
- **Today:** reminders for an old backup and the install's end
  ([architecture.md](architecture.md#sync-and-storage)).
- **One tap, no taps:** the usual meal, the morning's weight, a dinner idea and an earlier day's food in one
  or two taps with Undo; −1 and +1 rep on the next set; a daily automatic backup; the icon's long press
  and Siri shortcuts ([design.md](design.md#one-tap)).
- **Food: a meal in one sentence**, typed, dictated or said to Siri, and **recipes**: cook once, log a
  portion, with the fridge counting what is left ([architecture.md](architecture.md#food)).
- **Body:** the scale's 7-day trend against the trend the food log and calories-burned estimate
  predict.
- **A weekly goal check-in** on Food, **swap an exercise for today** and **a note per exercise** in a
  lift session, and **waist to height** on Body ([scores.md](scores.md),
  [architecture.md](architecture.md#lifts)).
- **A gentle way back** on Today after a break from logging, a **Face ID lock** and a **CSV export**
  ([design.md](design.md#today), [design.md](design.md#settings)).
- **Lifts:** drop sets, supersets and shorter rest for small lifts; **Food:** a meal to fill in, offline
  USDA foods and a nutrition label scan ([architecture.md](architecture.md#food)).
- **Ease of use:** a running session full screen, a 20, 30 or 40 min short session, reminders
  that log a usual meal or a typed weight from the notification, last week in review, rest mode that
  pauses streaks, treadmill sessions among Workouts, and a Fitness page with cardio fitness and
  heart-rate recovery trends ([design.md](design.md#look), [design.md](design.md#workouts)).
- **From the Watch's data:** sleep regularity and the day's daylight on Sleep, last night's vitals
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
- **Planning:** Today's plan from Recovery, a year in review, this week's load on Workouts, the Food ring
  and Strain caption reworded ([design.md](design.md#today), [scores.md](scores.md)).
- **Caffeine:** caffeine on foods, written to Apple Health, and the day's last caffeine against bedtime on
  Today's evening card ([design.md](design.md#food), [scores.md](scores.md)).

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
