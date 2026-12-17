# FlowState design

The accepted look and how the shared screens behave. Each feature's own rules are in
[architecture.md](architecture.md); [mockups/phase3.html](mockups/phase3.html) holds the page layouts and
[mockups/today.html](mockups/today.html) the look and Today's scores (option 4, the pick).

## Look

- **Claude cards on cocoa:** a flat cocoa page (21st.dev's Mocha Mousse theme), near-black cards
  and cream text (21st.dev's Claude theme), one terracotta accent. Akshat's pick from the
  site-built trials ([ui.md](ui.md#design-tools)). Every text colour clears 4.5:1
  on its surface.
- **Colour roles:** terracotta is controls and Recovery; Strain and steps mint, Sleep periwinkle,
  and food, heart and body one hue each (`Theme`). A Recovery band is always its word and symbol
  with its colour (▲ High, ● Medium, ▼ Low), since colour-blind eyes can't part them.
- **Panels:** 16 pt continuous corners, a hairline edge and a faint top light. Flat: the one
  gradient is the soft fill under Recovery's week line.
- **Type:** SF Pro throughout; numbers use even-width (tabular) digits so columns line up, and keep
  points, commas, slashes and × narrow (SF Mono gave each a digit's width).
- **Text size:** text follows the phone's setting up to about twice the standard size (`TextSize`).
  Rows stack at accessibility sizes; tables and rows of rings stop growing earlier. Rings, chart labels and
  page titles keep their size.
- **Tab bar:** Apple's, always expanded: Today · Train (titled Train, a Workouts/Lifts switch) · Food ·
  Body · Trends. A tap always shows a tab's main page.
- **A running session** (lift or treadmill) opens full screen over the tabs when it starts, its name as
  the title; the chevron hides it and it keeps running above the tab bar with its rest or minutes
  (iOS 26.1, `isEnabled`; before it, Lifts' Now row). That bar, Today's Next and the Now row open it
  again; its summary shows over it, then it closes.

## Today

Beside the gear, a bell (with a dot while one is new since last opened) opens Notifications: every
notification sent in the last 90 days by day, newest first, as the WHOOP app kept them. Each is
recorded when it is set and dropped if cancelled before it is due; rest-over alerts aren't kept. The
list stays on the phone, outside the backup.

In order: the day control, a crash note (6B: once, until dismissed, with the report to share),
What's new, one sentence, the way back after a break, a yellow note when a
[reminder](architecture.md#sync-and-storage) is due, Rest mode is on, Last week in review (the week's
first 2 days), the morning's weight, a yellow note when 2 or more of last night's vitals sit outside
your range (it opens Recovery), Last night's tags, the scores, Felt, Today's plan, what is next, Food, what is
done, the week and the Watch's values.

- **What's new** ([mockups/whats-new.html](mockups/whats-new.html) B): a row after an update; a tap
  opens the changes, and Done or ✕ hides it until the next build with news ([features.md](features.md)).
- **The sentence** comes from fixed rules, never AI. It names the Recovery band and what is next;
  a low score names its largest negative input, a medium one only when that input took at least
  0.15 off the composite. From 17:00 it looks back on training done. Food left is the Food panel's
  headline, never the sentence's.
- **Next** is the split's next workout until it was trained today or the week's sessions are done;
  Start session opens it on Train. It leads until training is done or evening begins.
- **Done** lists finished lifts, treadmill sessions and Health workouts, logged ones with their calories.
  A strength workout over at least half of a lift session, or any workout over half a treadmill
  session, is that session, not a second row.
- **The scores:** Recovery's card holds the score with its band, then its last 7 days over your
  usual range: weekday labels, the day marked, a soft fill. Strain and Sleep share a card below, each
  with a small grey week line over its usual range, so Recovery leads. Each opens its page. A line
  needs 2 days and a band the usual range's 14 ([Charts](#charts)). An empty score shows —; a
  learning one its days so far ("3/14 nights"); the footer explains them only while one is learning.
  Strain's caption names what it is made of ("8.0 from Run") or, with no workout, "from 60 min of
  heart rate". On a day Apple Watch sent a heart alert, Recovery's card ends with a line ("Apple Watch
  sent a high heart rate alert at 14:05", the bpm setting under it) opening a sheet: the day's alerts,
  what they are and Open Health; nothing on a day without one.
- **Today's plan** (until 17:00, once Recovery is scored): the suggestion in the band's mark ("A hard
  session fits", "Keep it easy or moderate", "Rest counts today"), Recovery's number and the week's
  days above your usual Strain; then **Strain to aim for** ("6.0–9.0 · 7.0 so far, in it"); marked as
  a suggestion.
- **Food** is one panel: what is left of the goal; one bar of eaten against the goal (yellow when over,
  "Eaten 1,450 of 2,300 kcal"), then burned in words ("Burned 1,620 so far · about 2,650 by midnight");
  the week's bank.
- **The week** row opens Your week: last week's review (Recovery, sleep, Strain and steps a day on
  average, training, food days, the 7-day weight and rest days, each beside the week before, then
  the sessions the split plans; for reading, no verdict), Rest mode, then streaks (food days, bedtime within 30 min of usual, lift sessions against
  the split) and milestone rings (longest run, lift record, nights tracked, 100 km run-and-walk
  month, green week, runs this month). Food-day and bedtime streaks take up to 2 missed days in any
  7 as rest, as the WHOOP app did: a rest day keeps a streak without adding to it, a third ends it.
- **Rest mode** (for rest or illness): on from today until turned off, with Undo. Its days neither count
  in a streak nor break it, and Today says it is on.
- **Last night** (tags, [mockups/tags.html](mockups/tags.html) 1A, 2B): above the scores until noon,
  only while nothing was tapped when Today opened (an earlier day shows That night, within 90 days).
  "From what you logged" chips are dashed with their time (caffeine with its mg, Low mood with its
  feeling; Mindful with its minutes alone); a tap drops one
  for that night (struck through) or brings it back. Then Alcohol, Travel, Stress, your own and Add a
  tag (it joins the card and tags the night; a long press takes yours off). Alcohol adds a Drinks
  − / + row from 1. Each tap saves with Undo; the footer states the rules.
- **Felt** (E4, [mockups/more.html](mockups/more.html) B): one row under the scores, only on a day with
  a State of Mind logged in Health: the latest log's feeling in Apple's seven steps ("Pleasant"), when
  it was logged and up to three of its words ("Logged 08:10 in Health · calm, content"; a day's mood
  reads "Your day, logged 21:00"). Read only; nothing is inferred and no score uses it.
- **Your usual** under a Watch value is the usual range below.

## One tap

Every one-tap save shows a short toast with Undo (`UndoToast`) and a vibration.

- **Morning weight:** from 4:00 to noon, until weighed in, Today starts at the last weight with −0.1 and
  +0.1; a tap on the number types it.
- **Usual meal:** at breakfast, lunch and dinner times, until that meal has food, Today's Food panel offers
  the foods eaten together on 3 of the last 14 days, each at its middle amount, with its calories.
  Log food there opens on the usual foods, without the keyboard; a tap on the row opens the meal to fill in.
- **Meal to fill in:** a box per food in its own unit, a "Last" chip that types last time's amount, Same as
  last time, Edit list, and one Log button with the total ([architecture.md](architecture.md#food)).
- **Way back:** after 3 days with no food or 7 with no weigh-in, for someone with 7 food days or a weigh-in
  before, a card under the sentence: "Pick up with one tap", when you last logged ("Last food Fri, Nov 27 ·
  weigh-in Mon, Nov 23"), the usual meal from before the break for the time of day (or an earlier meal's;
  Log food without one) and the weight saved in place. While it shows it carries the morning weight and
  the usual meal. A logged line ticks; the card is found again each time Today opens. Not now hides it
  for 7 days. It never mentions streaks or missed days, and a higher weight is saved like any other: logging fades in
  most trials ([PMC6416539](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC6416539/)), and weight rose before
  1,605 Withings users stopped weighing ([JMIR 2020](https://www.jmir.org/2020/3/e15790/)).
- **Food:** a dinner idea has a +; an empty day can copy an earlier one, which is shown before it is copied.
- **Typed meal:** the add sheet's search field takes a whole meal; each food is a row, a question is yellow
  with chips, one button logs all. **Quick add calories** (on Recent) logs calories, and protein, carbs
  and fat if typed, as one portion named "Quick add" or a typed name; no food is made, so it never
  joins Recent, and the footer adds up the macros' calories to check against a label. A search of
  only an energy ("450", "450 kcal", "1900 kJ") offers the same quick add, filled in, instead of
  reading a meal. **Favorites:** a leading swipe on any food, or the food form's Favorite switch,
  stars it; starred foods lead the Recent page by name, at the amount last logged, leave the Recent
  list below and carry a ★ in My foods. A logged entry's amount page has **Add again today**, the
  same food as eaten into that meal today, the way back to a quick add.
- **The fridge** on the Food page: each pot cooked in the last 4 days with portions left, counted from
  what was logged since. + logs one portion, Someone ate one takes one off unlogged, Finished ends the
  pot; its name opens the portions, the recipe and Cook it again.
- **Next set:** a lift session's next set is a large block: load and reps, −1 and +1, one Log button and
  Log and drop; the page scrolls to it after each set. A superset's pair is marked and alternates.
  With 2 or more planned sets left (not a warm-up, drop set or superset), **Log the 3 sets left as
  shown** logs them all at the shown load and reps, with no rest.
- **Icon's long press:** Log usual meal, Log weight, Start (or Continue) the next session, Scan food. iOS keeps
  the items from the last time the app was open, so none names a day.
- **Siri, Shortcuts, Action button:** log the usual meal or a spoken one (a card asks first, then offers Undo; an unknown food opens the
  app on it), log a weight
  (Siri asks for it), how am I today (needs an unlocked phone), start my session, and tag last night (Alcohol,
  Travel, Stress or your own; Alcohol asks how many drinks; a tag already on stays on). Settings lists the phrases.

## Days

One control on Today and the three score pages: a step back, the day's name, a step forward.
The name opens a month with each day's Recovery band. A past day reads as past and leaves out what
is next, waiting scores and the week. Food has the WHOOP app's week strip instead: the month's name
(it opens the month), the week's seven days with a dot for food logged and a ring for none, a step
or a swipe a week back or on; its month marks food the same way and counts the days with food.

## Charts

- **The usual range** is the median of the 60 days before, one robust spread either side (about two
  days in three), from 14 days; HRV on its log scale. It is drawn as a band.
- A headline says in words where the latest value sits; dragging reads any day; a missing day is a gap
  in the line.
- **Touch to read:** every chart shows a bubble at the finger (value, unit, when) with a rule and a
  selection tick (`ChartReading.swift`); bar charts dim the other bars.
- **Motion:** rings fill, score and total numbers count up on appear and roll when the day changes, with
  light haptics on the day control; bars rise on appear
  (`MotionNumber.swift`). Reduce Motion shows them still.

## Trends

- One metric at a time from chips, grouped (Heart: HRV, Recovery, sleeping heart rate, breathing
  rate; Sleep: time asleep, score; Activity: steps, Strain; Food: calories, protein; Body: weight)
  over 7 days, 30 days, 3 months or a year, with its group's other metrics below.
- Missing days are left out, never zero. Strain, steps, calories and protein build through the day,
  so they count finished days and end yesterday; the nightly metrics and weight include today.
- A month calendar under the metrics shows Recovery in band colours, or Sleep and Strain shaded by
  value; a tap reads a day, arrows change month. A finished month has Read <month>, a page of its best
  night, hardest day, Recovery average, running, lifting and weight change, each only with data.
  Below it a row opens the year (last year in January, this year so far after): Recovery by month as
  bars, then the best month, running, lifting, average night and weight change.
  Weight is the 7-day mean on each weighed day; food metrics are the days with food logged.
- After it, How you felt (round G 2A, only with a log in 30 days): each day's State of Mind from
  unpleasant to pleasant as a dot, the Low mood days in the accent, "Usually pleasant · 21 of 30 days
  logged"; a touch reads the day and its words.
- A Tags row after it opens Tags (3B): a panel a tag, ready ones first, "8 nights against 41 others";
  Recovery, HRV, sleeping heart rate, time asleep, next day's Strain and next day's calories eaten
  (round G 3A) with the change, both medians and "likely" range, or "No clear difference" (all
  unclear: one line). Recovery's card names only the night's. HRV's nights as dots, tagged in the accent,
  others grey, a tick at each median. A tag still collecting shows 5 steps ("2 of 5 nights").
  Under a ready tag, "Alcohol came with" (4C): each tag or Friday or Saturday evening far more common
  on its nights ([scores.md](scores.md)), two bars (its nights in the accent, the others grey) with
  "6 of 10" and "8 of 41"; then the tag without the main one, compared like the tag once it has 5
  nights, else 5 steps.

## Workouts

The last seven days come first (a symbol per day, the last labelled Today so it isn't read as the
Monday-first week below; the total, how it compares with your usual week),
then the workouts by week with each week's total; a treadmill session is a row that opens its summary,
unless a Watch workout covers it. Then Fitness: cardio fitness (VO2 max) and heart-rate recovery, each a
headline on its 3-month trend (the line through the readings; under 0.5 or 2 bpm is steady), its latest
reading and a year's chart (past 40 readings, faint dots under a line of weekly medians), read from
Health when the page opens; a third card, walking heart rate (under 1 bpm is steady), joins them. A workout's heart-rate zones are five numbered
rows, a word and a bar each, cool to warm (`Theme.zones`): Easy, Steady, Brisk, Hard, All-out.
After the last seven days: This week (exercise minutes by day in Strain's mint against a dashed even
pace to 150, lift days as terracotta dots, strength days in the footer) and Next run (up to the
30-day longest plus 10%, over those runs with the limit dashed), then Easy and hard (4 weeks of run
minutes stacked by week, zones 1–2 in blue under 3–5 in orange, the share as a headline), then This
week's load (8 bars of the average day's Strain over 7 days ending yesterday, the latest full mint,
over a grey band of the 4 spans before; no risk colours). A run 10% past that longest gets a
yellow note, without a chevron, above its splits. A run's route is coloured by pace, green fast to
orange slow against its own 10th–90th percentile, with a key and start and finish dots; Over the run then plots pace (higher is
faster), heart rate and the route's height as shade against distance, touch to read; stats add cadence;
How hard it was puts Apple's effort (ten steps, yours or the Watch's estimate) beside the workout's
Strain. This week shows a green Met at 150 minutes. Every workout's Heart rate panel draws its line in the
zone colours (touch to read) with the Watch's one-minute recovery after it. A lift session's summary adds
Your heart: strain, average and highest heart rate and a zone bar, read from Health when it opens. Fitness
shades cardio fitness with the middle half of FRIEND treadmill tests for your sex and age decade. A
workout page and a lift summary have a share button: one picture drawn on the phone (a run's route and
first three numbers, or each exercise's sets and best set with a barbell's whole weight), at one size,
sent only where you pick.

## Sleep and Recovery pages

Sleep ends with Sleep times, 14 nights: the regularity index and where it sits in your usual, then a
bar per night from falling asleep to waking, newest at the bottom, over the usual bedtime (dashed)
and its full-points band; then Breathing, the night's breathing disturbances an hour against your usual
(yellow above it) with 30 nights as a sparkline, then the day before's time in daylight, as context.
Time asleep's line says why the need is what it is (target plus debt, or minus naps); under Sleep you
need tonight, Where it comes from draws the 7 nights the debt counts, each against the target (short ones
below in the sleep colour, long ones muted above). After Stages,
Heart rate overnight charts the night's five-minute medians, the low marked, over your usual sleeping heart
rate. From 18:00 until then, Today shows Tonight: a time to be in bed, why, and a one-tap reminder 30
minutes before (a local notification). Strain's headline
sets the day against your usual day ("so far" today); Steps by hour, under its heart rate, is 24 mint bars
labelled every 6 hours, with the day's total and busiest hour below. Recovery's Last
night's vitals lists each vital with your range, a small band with the value as a dot (yellow
outside), wrist temperature as a change from your middle, and "N of M outside". The night's tags sit
under Recovery's score ("Last night: Alcohol · 2, Late meal"), then the day's heart alerts ("Apple
Watch: low heart rate alert 03:40", What this is opens the same sheet); Your tags, 90 days, near the end, has a
row a tag naming only what is clearly different, each opening Tags.

## Food

The ring says what is left of the goal ("left of goal"); when the week's bank changes today, the line
under it offers that as room, never as a new goal ("This week's savings leave room for up to 3,109 kcal
today"). A food can carry caffeine (mg,
typed or from a barcode, blank counting as none; USDA's Foundation Foods don't list it); Today's Tonight card then adds the
day's last caffeine against bedtime and the total. Then meals, the eating window (first to last food of
50 kcal or more, the Late meal line, with the 7 days before's average from 3 days; only with two meals;
"so far" today; no target, no verdict), Water (round H 2A: the day's total with other apps' water
from Health, "4 added · last 14:20", and +250 ml and +500 ml, or +8 and +16 fl oz with miles, each a
tap with Undo; a tap on the total lists the glasses to delete one; no target), protein left for dinner, protein by meal (each meal against 0.4 g/kg, green once reached) and
calories burned, then This week: the Calorie bank card (what's banked since the week's first day,
Over N days or All today while there is a bank and days left, and what today can eat), the week's
calories with their chart, and the goal check-in. A meal's ••• copies an earlier
day's, saves, edits or deletes it.

The add-food sheet (from Food's buttons and Today's Log food: Recent, My foods, Saved meals, search
over all) stays open: + logs the amount shown, a tap on a name opens its amount first, and a bar
totals the visit, with Undo.

The amount screen types in the food's unit, or in one of up to two units of its own ("1 scoop =
29 g", set in the food editor or brought from WHOOP) through a Grams | Scoops switch with ½, 1, 1½
and 2 of it; the diary then reads "1½ scoops · 43.5 g". On today, with calories left, a What's left
pick fills them: rounded down to the gram, or to a quarter of a piece or unit.

## Calories burned

Picked from the Energy v2 mockup (option A on every line). Food's Calories you burn: the total so far
today, About … by midnight, the inputs, a bar of each part's share and a row per part with its colour
(asleep, awake, walking, each session, digestion, the weight match), Apple's number in grey; then
Learned from your weight. A treadmill session on Train's Lifts: Walk · Run · Stair climber, the clock,
calories so far and per hour, − and + for speed (0.1 mph or km/h) and incline (1%) or steps (5), Held the
rails, its parts and Finish; its summary adds any Watch workout over it. A lift session's summary shows
its calories as a range with Apple's beside.

## Body

The headline is the 7-day average, then one sentence on where it is heading against the goal, then
the day the goal weight is reached, only while the trend leads there (an estimate), else the goal.
Two or more measurements that did not change fold into one row. A cut that loses too fast, or is low on
protein or fibre, gets one yellow note under the heading; a tap explains it. Measurements opens with
waist to height: the ratio, how far from half the height, its change and a sparkline; a tap explains it.
Body fat is one sentence, a direction between averages, never a single reading as a big number.

## How this works

Every page ends with one line that opens its explanation (`HowItWorks`, numbers read from the rules).
Method text lives there; under a chart stays only what its marks mean, and every score keeps its
inputs on the page.

## Settings

Opened from Today's gear (`-FlowStatePage settings` in demo mode); features.md
lists its rows. Units change only display and entry: weight as weighed, kg or lb; tape in or cm
(stored in inches); km or mi (metres); kcal or kJ (kcal). Calories left alone in a form keep their
exact value. The 5 km best and 100 km month keep their names in miles; climb stays in metres. The
signing row is green, amber at 2 days left and red at 1.

- **Reminders:** Usual meals and Morning weigh-in, off until turned on (which asks for notifications).
  Each comes 45 min after its usual time (the middle of each day's first time over 14 days, from 3 days),
  only while not logged, today and tomorrow, set again after each change. A meal's Log it logs its usual
  meal and Something else opens the add sheet; the weigh-in takes a typed number. Both need the phone
  unlocked. Morning note, also off until turned on, comes after a sync before noon, once, only when last
  night was off ([scores.md](scores.md)); Health is readable only while the phone is unlocked.
- **This install, Problem reports:** each crash and freeze Apple's MetricKit reported on this iPhone,
  newest first: what happened in words and Apple's names, when, the build, the tab on screen (or in the
  background), each report's JSON to share or Share all (storage: [architecture.md](architecture.md)).
- **Privacy, Lock with Face ID:** off until turned on, which asks for Face ID once. The whole app locks
  at launch and after 1 minute away ("FlowState is locked", Unlock with Face ID, the passcode as
  fallback); the app switcher shows the cover. Siri and the icon's long press still log.
- **Backup, Import foods from WHOOP** ([mockups/whoop-foods.html](mockups/whoop-foods.html) 1A, 2A):
  Files opens for WHOOP's database export; the sheet counts the saved foods, says what is skipped
  (already in My foods by name and brand, or no name or nutrients), lists the first 5 with calories
  and macros per 100 g or ml (or per piece, for a food WHOOP counted in its own unit such as
  links: WHOOP stores those per 100 pieces; WHOOP's measures, "1 scoop = 29 g", become the serving),
  and Add N foods adds the rest; Settings then says how many.
- **Backup, Export as spreadsheet:** a sheet lists food.csv, water.csv (in ml), weights.csv, measurements.csv, sets.csv
  and tags.csv (each night's tapped and dropped tags, by its morning) with row counts and shares all 6
  as "FlowState 2026-12-02.zip". Each value has a unit column, as
  typed (tape in the unit shown); not encrypted, no photos, and never a restore path.
