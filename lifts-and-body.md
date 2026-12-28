# Lifts and Body

How the lift log and body tracking behave, screen by screen: the accepted rules and their sources.
Scope is in [features.md](features.md), the look in [design.md](design.md), formulas shared with
the scores in [scores.md](scores.md).

## Lifts

- **Between sessions:** the next workout in the split's order, when it was last done, its
  exercises, its length (initially 40 s per planned set plus rest) and this morning's Recovery; the week's
  sessions and sets against last week's same days; recent sessions; a treadmill session. Short on time
  (20, 30 or 40 min) keeps the first exercises at up to two sets each. In Edit workout,
  **Finish by** estimates the full plan or the longest available slot that fits from now,
  using the chosen equipment. Applying it changes today's preview only. The clock never ends a session.
- **Personal timing** uses the median elapsed minutes from the latest eight matching full sessions
  within sixteen weeks, starting at three. Matching requires the same routine, exercise identities
  and working set counts. Trim outer quarters for the displayed range. Scale the time budget for
  shorter previews and starts. Rest and transitions are included in elapsed time.
- **Usual alternative** leads Swap after the same substitution has working sets in two of
  the last sixty finished sessions. Rank by frequency then recency, excluding exercises already present.
- **Do later** moves the exercise or superset behind other work in this session.
  Bring it forward or wait for the return prompt. Continue, swap before the first set,
  or skip the rest and keep logged sets. The saved split stays intact. The finish
  estimate uses remaining rest and planned timing until two working-set gaps of
  10–600 seconds are available, then uses the middle gap. The starting plan's
  duration stays with the session for future comparison.
- **The session:** one table per exercise (set, last time, load, reps, ✓). Grey fields repeat
  the set before, else the same set last time; ✓ logs, a tap corrects a logged set, a swipe
  deletes. A bar over the keyboard steps the number (5 lb, 2.5 kg or your own steps, 1 rep), names a barbell's
  plates and logs the set. The screen stays on; changes apply to the stored session. An
  exercise's ••• shows its history.
- **Left and right:** an exercise done one side at a time (guessed from names such as "single-arm" or
  "split squat", or chosen in its form or •••) logs each side's reps, shown "20 × 10/8". The set
  counts the side with fewer, so records and the next aim never credit reps one side didn't do. The
  choice made in a session also changes its split. A timed exercise times each side in turn.
- **Your weights:** Settings, Units and shortcuts, takes the plates you have and the steps between your
  dumbbells and machine pins, for kg and lb apart. Suggested loads, warm-ups, drop sets, − and + and
  the plates named keep to them; nothing chosen keeps a commercial gym's. How many of each plate isn't asked.
- **Swap for today:** before an exercise's first set, swap offers past ones with its main muscle (up to
  8, with last time), then all; the split stays, and Undo returns it.
- **Notes:** one per exercise name, up to 200 characters, under the name in any workout.
- **Rest:** a bottom strip counts down the exercise's rest after each set (unset: 1:30 for only biceps,
  triceps, shoulders, calves or abs, as past 90 s adds no growth
  ([2024](https://doi.org/10.3389/fspor.2024.1429789)); else 2:30), with −15 s,
  +15 s and Skip (the last two on the lock screen too); an alert marks its end. Past its end the strip turns yellow and counts up ("Rest
  over by +0:25", for up to 15 minutes) until the next set or Done. It asks how many more reps the set had in it (0 to 4+; not after a timed hold),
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
  of the earlier ones (Hevy's reminder). The open exercise shows it as a row with Swap, about 10%
  lighter and 2 more reps at last time's load; the last two only fill the set in. No load drops by itself.
- **Adding an exercise:** one form, past exercises above it; loads compare only within the same
  name, load type and setup.
- **The split:** workouts in rotation order, each a page of exercises (drag, swipe to remove)
  with their sets and rest.
- **Starter splits:** the Split page offers Full body (3 days), Upper/Lower (4), Upper/Lower 5 days
  (upper body three times, machines and cables, cable fly) and Push/Pull/Legs (6). Each shows its
  workouts, sets a week per muscle and suggested lift days; adding one saves its workouts after
  yours (a taken name gets "(2)"), in lb or kg, and can set the week plan's lift days (the picker
  starts from those already in Settings, else the template's). Every workout
  stays under 11 sets a muscle (`Lifts/StarterSplit.swift` cites the evidence).
- **Finished sessions:** a tap on a recent session opens it to correct sets, exercises, start and length;
  its sets move with it. Log a past session fills in a split's workout or an empty one and spreads its
  sets evenly over the length, since calories read the gaps. Nothing saves until Save, and a workout
  already in Apple Health keeps its time.
- **Timed exercises:** the Timed hold load type logs seconds, with any weight held as the load. − and +
  move 5 seconds and Time this hold fills them in, vibrating at the target. Longer is better at the
  same load; a hold estimates no max, so it has no strength line.
- **Muscle picture:** a front and back body above the bars, each muscle filled by this week's sets
  against its usual week.
- **Sets per muscle:** this week's sets (drop sets too) beside a usual week (the mean of the lifted weeks in
  the last 8, from 2). A main muscle counts one, a helper half, the best-fitting count in 67 studies
  ([2025](https://doi.org/10.1007/s40279-025-02344-w)); no target is set. The muscles are guessed from
  the name, changed where the exercise is edited, and hold for every past session.
- **Exercises:** Train → Exercises lists every exercise logged, once per name, load type, unit and
  setup, grouped by its first main muscle, with search, its sessions and the change in estimated max
  over the last 6. Its page charts the estimated max or the best set per session, with the heaviest
  set, the most reps, its note and every session. Its menu's Merge into… lists only exercises logged
  the same way and unit, asks first, and renames every session and split entry (notes joined); it
  can't be undone. A Strength row opens its page.
- **Strength:** the line through each session's best estimate (Epley, sets of 10 reps or fewer:
  [2023](https://doi.org/10.1007/s40279-023-01937-7)) over 8 weeks, from 4 sessions over 3 weeks, the
  five most done. A 1-rep max shows only where the whole load is known. Under 2% is no clear change, as
  a real test varies 4.2% ([2020](https://doi.org/10.1186/s40798-020-00260-z)).
- **Finishing:** the summary shows the calories (a range), records, each
  exercise's best set against last time, and the Save to Apple Health switch (off by default, remembered).

## Body

- **The page:** the 7-day mean with the 4-week trend (the least-squares slope of the daily
  weights, needing four weighed days over two weeks) and the body goal; the 12-week chart of
  daily weights, the mean and the goal's target line; the weekly change (none after a week with
  no weigh-in), accented on target; the
  latest tape with each site's change over four weeks; the newest two photo
  sets, older ones on request; the scale against the food log. Weights read in the Settings unit, else as weighed (the page
  in the latest weigh-in's); tape in inches or cm.
- **Weighing in:** the hero's Log weight opens a sheet starting at the last weigh-in, with ±0.1 steps,
  kg or lb, the time and Cancel; it saves to Apple Health. The day's first weigh-in is its weight; later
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
  same day edits that day's session. All measurements lists every session: a tap corrects one, a
  swipe deletes it.
- **Photos:** front, side and back in turn with last time's same-pose photo faint on top, a
  10-second timer and the camera switch; each is checked before it is kept. Comparing needs
  photos from two days and shows them side by side for one pose, each with that day's 7-day mean.
- **The body goal** (removable; the one before it then counts): cut, maintain or bulk, an optional goal weight, a rate per week (up to 1.5 kg)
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
