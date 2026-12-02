# Features

Accepted scope for the first daily-use build; what is built so far is the status in
[CLAUDE.md](CLAUDE.md).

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
  maintenance/budget calorie view. Logged food is written to Apple Health.
- **Lift log:** sets, reps and load against last time, a rest timer with an alert, the split's
  rotation and editor, records, and an optional strength workout in Apple Health
  ([architecture.md](architecture.md#lifts)).
- **Body and Progress:** weight (written to Apple Health), measurements, progress photos from
  FlowState's own camera, a body goal with a goal weight, rate and end date, and the Body page
  ([architecture.md](architecture.md#body)).
- **Trends:** each metric over 7 days, 30 days, 3 months and a year, against your usual range
  ([design.md](design.md#trends)).
- **Settings** (Akshat's request), opened from Today: the week's first day (Monday by default),
  used by the calorie bank, Strain's week and Body's week blocks, the bank's spread, goals, sleep
  target, weight, tape, distance and energy units, the Health write switches, barcode lookup, a Face ID
  lock, encrypted backup and restore, a spreadsheet export, signing and diagnostics ([design.md](design.md#settings)).

## Added from the mockups

Accepted with the design ([design.md](design.md#look)); each is built with its
screen.

- **Today:** one sentence on how you are and what is next, for today or any earlier day; eaten, goal
  and maintenance estimate (and Apple's burn) on one line; the week's streaks and goals as bars
  (food logged, bedtime, lift sessions); records and milestones as rings (bests, distance and night
  goals) ([design.md](design.md#today)).
- **Strain:** this week's summed load against the 4-week weekly mean.
- **Workouts:** easy-run pace at the same heart rate, weekly, as a fitness trend.
- **Food:** protein left for dinner, with saved meals that fit.
- **Food and Today: weekly calorie bank** (Akshat's request). A Monday-to-Sunday budget, the sum
  of each day's goal; each finished day banks its goal minus what was eaten, and the days left
  share the bank evenly, never below BMR. A day with nothing logged neither banks nor spends; the
  bank never moves the daily goal. Beside it, the finished days' gap to the maintenance estimate,
  labelled, with a rough kg ([architecture.md](architecture.md#food)). Today's food card shows
  the bank and what is left.
- **Lifts:** the next planned session (last done, exercises, length); reps left, warm-ups and rep
  ranges; sets per muscle this week and strength over 8 weeks ([architecture.md](architecture.md#lifts)).
- **Food:** the calories you burn learned from food and weight, the formula folded under it.
- **Body:** one line when a cut loses too fast or is low on protein or fibre
  ([scores.md](scores.md)).
- **Today:** reminders for an old backup and the install's end
  ([architecture.md](architecture.md#sync-and-storage)).
- **One tap, no taps:** the usual meal, the morning's weight, a dinner idea and an earlier day's food in one
  or two taps with Undo; −1 and +1 rep on the next set; a daily automatic backup; the icon's long press
  and Siri shortcuts ([design.md](design.md#one-tap)).
- **Food: a meal in one sentence**, typed, dictated or said to Siri, and **recipes**: cook once, log a
  portion, with the fridge counting what is left ([architecture.md](architecture.md#food)).
- **Body:** the scale's 7-day trend against the trend the food log and maintenance estimate
  predict.
- **A weekly goal check-in** on Food, **swap an exercise for today** and **a note per exercise** in a
  lift session, and **waist to height** on Body ([scores.md](scores.md),
  [architecture.md](architecture.md#lifts)).
- **A gentle way back** on Today after a break from logging, a **Face ID lock** and a **CSV export**
  ([design.md](design.md#today), [design.md](design.md#settings)).
- **Lifts:** drop sets, supersets and shorter rest for small lifts; **Food:** a meal to fill in, offline
  USDA foods and a nutrition label scan ([architecture.md](architecture.md#food)).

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
