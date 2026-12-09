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
  Apple's RMSSD type and the first iOS that has it (item 15 in [research/enhancements.md](research/enhancements.md)).

## 3. Features: checks on the phone and with the Watch

- [ ] With the Watch: a night slept in another time zone stays on the morning it ended (it needs
  Health's time zone on the Watch's sleep samples; without one, the phone's zone is used).
- [ ] With the Watch: the scores' waiting states clear on schedule (14 nights, 7 quiet days)
  and the 10 min heart-rate cover holds on Akshat's Watch.
- [ ] With the Watch: the four screens read right on the phone (rings, charts, waiting states).
- [ ] On the phone: a lift session logged with the number bar, and a meal copied.
- [ ] On the phone: each tab tap opens that tab's main page (unit-tested only); allow Caffeine in
  Health's prompt.
- [ ] On the phone: last month's review against Health and the lift log; easy and hard after real runs; Today's plan on a low morning.
- [ ] On the phone: the morning note on an off night (and none on an ordinary one); a run and a lift
  session shared to Photos.
- [ ] On the phone: the bedtime reminder arrives; overnight heart rate and a lift session's heart
  against Health's heart-rate chart.
- [ ] On the phone: reading a chart by touch, the run page on a real outdoor run (route colours, effort
  after rating it on the Watch), breathing disturbances against Health's Sleep, walking heart rate.
- [ ] On the phone: Today's note to allow the new Health types (daylight, breathing, walking heart
  rate, effort). With the Watch: regularity, vitals ranges, exercise minutes and daylight against
  Apple's Health and Vitals apps over two weeks of real nights.
- [ ] On the phone: a meal reminder's Log it and a typed weight from the lock screen, a session hidden
  and reopened from the tab bar, and Fitness against Health's cardio fitness.
- [ ] On the phone: a smart scale's weigh-in shows in Weigh-ins with its app, and FlowState's own
  weigh-ins don't show twice.
- [ ] On the phone: a treadmill walk logged beside the Watch's Indoor Walk, a lift session's calories,
  and Food's calories so far against Apple's on a real day.
- [ ] On the phone: a label scan of a real European and US label, a drop set, a superset's rest, and the
  meal to fill in from Today's usual row.
- [ ] On the phone: the way-back card after a real break, the lock after a minute away and in the app
  switcher, and the zip opened in Numbers.
- [ ] On the phone: the check-in's Use and Undo, a swap mid-session and its Undo, a note, and the waist
  line with Health's height.
- [ ] On the phone: dictating a meal, and Siri's Log food with a known and an unknown food.
- [ ] On the phone: allow State of Mind from Today's note, log a mood in Health, then Felt shows it;
  an unpleasant day's mood shows Low mood on the next morning's card.
- [ ] On the phone: the Last night card on real mornings (taps, drinks, Undo, a tag of your own, a
  dropped late meal), and Siri's "Tag last night Alcohol" with its drinks and a tag of your own. With the Watch:
  the Tags page once 5 tagged nights exist, checked against Recovery, and its companions and next-day rows on real nights.
- [ ] On the phone: Food's eating window on real days, and How you felt on Trends after a few mood logs.
- [ ] On the phone: allow mindful sessions and water from Today's note; a Mindfulness sit shows Mindful
  the next morning; Food's water buttons, Undo and a delete reach Health, with another app's water counted.
- [ ] On the phone: a problem report arrives after a relaunch (a freeze, or a crash if one happens),
  with Today's note, Share and Dismiss.
- [ ] On the phone: automatic backup's folder still works after a relaunch and a re-install; the icon's
  long press; each Siri phrase, and the usual meal from the Action button, under free signing.
- [ ] On the phone: a reminder's notification at 9:00, and its permission question.
- [ ] With the Watch: a real run's splits, zones and route match Apple's Fitness app.
- [ ] With the Watch: read `physicalEffort` and flights climbed against the 1.3 awake factor
  ([calories.md](calories.md)); read and add nothing until compared on real days.
- [ ] On the phone: a barcode scan and lookup, the rest alert with the screen locked, and a
  session saved to Health as a strength workout.
- [ ] On the phone: the camera's outline lines up, the timer, a photo saved without metadata and
  absent from the photo library, a weigh-in and its correction reaching Health.
- [ ] On the phone: export a backup to Files and restore it into the app; the Health switches
  stop and resume writes.

## 4. Daily use

- [ ] Phone checks per feature, the seven-day refresh, restore from export, then WHOOP's slot is
  formally retired (its IPA stays cached).

## Open decisions

- None.
