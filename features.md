# Features

Accepted scope in the source tree. The verified package is in [setup.md](setup.md) and device checks are in
[todo.md](todo.md). The lift log's and Body's rules are in [lifts-and-body.md](lifts-and-body.md).

## At launch

- **Personal shortcuts** use local history for meal portions, workout durations and preferred swaps.
  Pause offers an optional personal plan. Settings includes a [selective text export](design.md#settings)
  and a check of the latest readings, sessions, diary entries, backups and signing.

- **Today** follows the [daily plan](design.md#today). Choose a first task, try one task for today,
  open hourly steps or replay the day. Each tab has a date-aware Log menu. Quiet mode
  reduces visible counts and scores on summaries. Preview it and choose where Body opens.
- **[Take a moment](design.md#take-a-moment)** offers a short, optional check-in and a
  quieter food diary. The guidance encourages regular eating and seeking professional
  support for recurring distress, following [NHS guidance](https://www.nhs.uk/mental-health/conditions/binge-eating/treatment/),
  [NICE NG69](https://www.nice.org.uk/guidance/ng69/chapter/recommendations#treating-binge-eating-disorder)
  and [CCI's self-help module](https://www.cci.health.wa.gov.au/~/media/CCI/Consumer-Modules/Break-Free-From-ED/Break-Free-From-ED---08---Binge-Eating.pdf).
  It does not diagnose, track episodes, reward resisting food or suggest compensation.
- **Planning and comparisons** include this week's schedule, a time and equipment preview
  for a single lift session, comparable runs, saved dinner suggestions and group portions,
  budget previews, four- and twelve-week body comparisons, paired weekly readings and a
  two-week night-tag observation. Preview scheduling conflicts before saving. Tap a weekday
  to replay both days. Scores, trends, weight and burn estimates explain their sources.
  Store unresolved meals as drafts until ready to log. Restore previews the unlocked file before confirmation.
- **Recovery:** our own daily score from overnight HRV, resting heart rate, sleep, wrist
  temperature and respiratory rate against personal baselines. Each input and its effect is shown.
- **Strain:** our own day load from Watch heart rate and workouts.
- **Sleep:** Apple's stages and timing, our Sleep score, sleep need and consistency.
- **Workouts:** runs, walks and other sessions recorded with Apple's Workout app, imported with
  route, splits, heart rate and our analysis (pace, effort, personal bests).
- **Food diary:** meals, My foods, saved meals, macros and goals, barcode lookup, and a
  calories-burned/budget view. Logged food is written to Apple Health. WHOOP's saved foods can be
  imported once into My foods (calories, protein, carbs, fat and fibre). The serving-first editor
  follows package labels, and food picker buttons open a portion to confirm before logging.
- **Lift log:** sets, reps and load against last time, a rest timer with an alert that counts on past
  its end, the split's rotation and editor, four starter splits to add from the Split page, records,
  an exercise library with a page per exercise and merging two names of one exercise, and an
  optional strength workout in Apple Health
  ([Lifts](lifts-and-body.md#lifts)).
- **Body and Progress:** weight (written to Apple Health; a smart scale's weights read from it), measurements, progress photos from
  FlowState's own camera, a body goal with a goal weight, rate and end date, and the Body page
  ([Body](lifts-and-body.md#body)).
- **Trends:** each metric over 7 days, 30 days, 3 months and a year, against your usual range
  ([design.md](design.md#trends)). Steps also count the days at 7,000 or more, past which the risk of
  death fell little in a review of 57 studies
  ([Ding 2025](https://pubmed.ncbi.nlm.nih.gov/40713949/)); no daily target is set.
- **Settings**, opened from Today or Log, includes the week's first day (Monday by default),
  used by the calorie bank, Strain's week and Body's week blocks, the bank's spread, goals, sleep
  target, weight, tape, distance and energy units, the Health write switches, barcode lookup, reminders that log, a Face ID
  lock, encrypted backup and restore, a spreadsheet export, signing and diagnostics ([design.md](design.md#settings)).
  On iOS 27, Diagnostics lists our overnight RMSSD beside Apple's for 14 nights, with their median
  difference once 5 nights have both; no score reads Apple's.

## Added from the mockups

Accepted with the design ([design.md](design.md#look)); each is built with its
screen.

- **Today:** a daily summary and a separate next lift when available; eaten against
  the goal, with calories burned so far and by midnight in words, and with a cut or bulk rate what to
  eat today for it (the midnight burn less the rate at 7,700 kcal per kg); the week's streaks and goals as bars
  (food logged, bedtime, lift sessions); records and milestones as rings (bests, distance and night
  goals) ([design.md](design.md#today)).
- **Strain:** this week's summed load against the 4-week weekly mean; steps by hour (Athlytic's),
  iPhone and Watch counted once, with the day's total and its busiest hour.
- **Workouts:** easy-run pace at the same heart rate, weekly, as a fitness trend.
- **Food:** protein left for dinner, with saved meals that fit.
- **Food and Today: weekly calorie bank** (Akshat's request). A week's budget from the chosen first day, the sum
  of each day's goal; each finished day banks its goal minus what was eaten, and the days left
  share the bank evenly, or one day takes it all (All today on its card), never below the lower of BMR
  and the goal. A day with no food or incomplete energy neither banks nor spends. The
  bank never moves the daily goal. Beside it, the finished days' gap to calories burned,
  labelled, with a rough kg ([architecture.md](architecture.md#food)). Today's food card shows
  the bank and what is left.
- **Lifts:** the next planned session (last done, exercises, length); reps left, warm-ups and rep
  ranges; timed holds; finished sessions corrected and past ones logged; sets per muscle this week with a muscle picture, and strength over 8 weeks ([Lifts](lifts-and-body.md#lifts)).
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
- **Everyday controls** include day modes, deferred lifts, a live finish estimate, editable meal
  and day copies, partial logs, personal food ideas, local questions, a weekly summary and
  searchable Settings ([design.md](design.md)).
- **Shortcuts** include the usual meal, morning weight and yesterday's meal with Undo,
  −1 and +1 rep on the next set, a daily automatic backup, the icon's long press
  and Siri shortcuts ([design.md](design.md#one-tap)).
- **Food: a meal in one sentence**, typed, dictated or said to Siri, and **recipes**: cook once, log a
  portion, with the fridge counting what is left ([architecture.md](architecture.md#food)).
- **Body:** the scale's 7-day trend against the trend the food log and calories-burned estimate
  predict.
- **A weekly goal check-in** on Food, **swap an exercise for today** and **a note per exercise** in a
  lift session, and **waist to height** on Body ([scores.md](scores.md),
  [Lifts](lifts-and-body.md#lifts)).
- **A gentle way back** on Today after a break from logging, a **Face ID lock** and a **CSV export**
  ([design.md](design.md#today), [design.md](design.md#settings)).
- **Lifts:** left and right reps, suggestions from the weights you have, ways past a stall, drop sets, supersets and shorter rest for small lifts; **Food:** a meal to fill in, offline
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
- **Planning:** a training suggestion under Health on Today with a Strain to aim for, a year in review, this week’s load on Workouts and weekly comparisons on Trends ([design.md](design.md#today), [scores.md](scores.md)).
- **Week plan** (Akshat's request): lift and run weekdays, a run's minutes and place in Settings. Today
  says the day's plan and the week's count; a planned day that passed undone carries to the next free
  day, without comment (plans of when and where: a small effect, 0.31,
  [Bélanger-Gravel 2013](https://doi.org/10.1080/17437199.2011.560095)). Send puts the next 2 weeks'
  runs (up to 15) in the Watch's Workout app at 07:00 through WorkoutKit, replacing FlowState's earlier ones.
- **Widgets** (Akshat's request): Today's scores, food left
  and the plan's line on the home screen (small, medium) and lock screen, brought up to date whenever you leave the app; a lift
  rest counts down on the lock screen and in the Dynamic Island, with +15 s and Skip, and an alert says when it is over.
- **Caffeine:** caffeine on foods, written to Apple Health, and the day's last caffeine against bedtime on
  Today's evening card ([design.md](design.md#food), [scores.md](scores.md)).
- **Night tags:** open Tag last night on Today before noon to tap Alcohol (with drinks), Travel, Stress or
  your own, beside tags from your logs (late caffeine, a late meal, a late workout, Rest mode as Sick day,
  an unpleasant mood logged in Health as Low mood, mindful sessions as Mindful);
  a Tags page from Trends with each tag's nights against the others over 90 days, and Recovery's tags;
  Siri's "Tag last night" tags it hands-free; the Tags page says what usually came with a tag and
  compares the tag without it once it can. Tags stay in FlowState: in the backup and the spreadsheet, never in Health, and nothing is inferred
  from body data ([scores.md](scores.md)).
- **Mood:** State of Mind logs read from Apple Health (a new read permission): Today's Mood row with the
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
  build's too; never on a first install, and hidden once read or dismissed. The words live in the app
  ([design.md](design.md#today)).

## Not at launch

- Pushups (Akshat left it out).
- An own Apple Watch app.
- Phone-side GPS run recording and voice cues: the Workout app replaces them.
- Importing WHOOP history: its diary, saved meals and body data.
- The WHOOP band.
- Mockup ideas left out: a bedtime target (removed from WHOOP at Akshat's request), bench
  sessions by recovery and bedtime-to-HRV pairs (too few samples to mean much).

## Open scope questions

See [todo.md](todo.md#open-decisions).
