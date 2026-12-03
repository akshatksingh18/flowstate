# FlowState design

The accepted look and how the shared screens behave. Each feature's own rules are in
[architecture.md](architecture.md); [mockups/phase3.html](mockups/phase3.html) holds the values.

## Look

- **Jewel black palette:** pure black ground for the OLED screen, near-black panels, near-white
  text. Every text colour clears 4.5:1 on its panel.
- **Colour roles:** emerald is controls and Recovery only; Strain and steps coral, Sleep periwinkle,
  and food, heart and body one hue each (`Theme`). A Recovery band is always its word and symbol
  with its colour (▲ High, ● Medium, ▼ Low), since colour-blind eyes can't part them.
- **Panels:** 26 pt continuous corners, a hairline edge and a faint top light.
- **Colour mesh background:** soft emerald and periwinkle washes, Akshat's pick and the one
  exception to the no-gradient rule; everything else is flat.
- **Type:** SF Pro for text; SF Mono with tabular figures for numbers and page titles.
- **Text size:** text follows the phone's setting up to about twice the standard size (`TextSize`).
  Rows stack at accessibility sizes; tables and rows of rings stop growing earlier. Rings, chart labels and
  page titles keep their size.
- **Tab bar:** Apple's, always expanded: Today · Train (a Workouts/Lifts switch) · Food · Body ·
  Trends. A tap always shows a tab's main page. A running lift session sits above it with its rest
  or minutes, except on its own page; that needs iOS 26.1 (`isEnabled`), before it the session is
  only on Train.

## Today

In order: the day control, one sentence, the way back after a break, a yellow note when a
[reminder](architecture.md#sync-and-storage) is due, the morning's weight, the three rings, what is next, Food, what is done, the week
and the Watch's values.

- **The sentence** comes from fixed rules, never AI. It names the Recovery band and what is next;
  a low score names its largest negative input, a medium one only when that input took at least
  0.15 off the composite. From 17:00 it looks back: training done, then food left.
- **Next** is the split's next workout until it was trained today or the week's sessions are done;
  Start session opens it on Train. It leads until training is done or evening begins.
- **Done** lists finished lifts, treadmill sessions and Health workouts, logged ones with their calories.
  A strength workout over at least half of a lift session, or any workout over half a treadmill
  session, is that session, not a second row.
- **Food** is one panel: what is left of the goal, eaten against burned so far and by midnight on one
  line, the week's bank.
- **The week** row opens streaks (food days, bedtime within 30 min of usual, lift sessions against
  the split) and milestone rings (longest run, lift record, nights tracked, 100 km run-and-walk
  month, green week, runs this month).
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
  with chips, one button logs all. **Fridge:** + on a cooked pot logs one portion.
- **Next set:** a lift session's next set is a large block: load and reps, −1 and +1, one Log button and
  Log and drop; the page scrolls to it after each set. A superset's pair is marked and alternates.
- **Icon's long press:** Log usual meal, Log weight, Start (or Continue) the next session, Scan food. iOS keeps
  the items from the last time the app was open, so none names a day.
- **Siri, Shortcuts, Action button:** log the usual meal or a spoken one (a card asks first, then offers Undo; an unknown food opens the
  app on it), log a weight
  (Siri asks for it), how am I today (needs an unlocked phone), start my session. Settings lists the phrases.

## Days

One control on Today, the three score pages and Food: a step back, the day's name, a step forward.
The name opens a month with each day's Recovery band. A past day reads as past and leaves out what
is next, waiting scores and the week.

## Charts

- **The usual range** is the median of the 60 days before, one robust spread either side (about two
  days in three), from 14 days; HRV on its log scale. It is drawn as a band.
- A headline says in words where the latest value sits; dragging reads any day; a missing day is a gap
  in the line.

## Trends

- One metric at a time from chips, grouped (Heart: HRV, Recovery, sleeping heart rate, breathing
  rate; Sleep: time asleep, score; Activity: steps, Strain; Food: calories, protein; Body: weight)
  over 7 days, 30 days, 3 months or a year, with its group's other metrics below.
- Missing days are left out, never zero. Strain, steps, calories and protein build through the day,
  so they count finished days and end yesterday; the nightly metrics and weight include today.
  Weight is the 7-day mean on each weighed day; food metrics are the days with food logged.

## Workouts

The last seven days come first (a symbol per day, the total, how it compares with your usual week),
then the workouts by week with each week's total. A workout's heart-rate zones are five numbered
rows, a word and a bar each, cool to warm (`Theme.zones`): Easy, Steady, Brisk, Hard, All-out.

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

- **Privacy, Lock with Face ID:** off until turned on, which asks for Face ID once. The whole app locks
  at launch and after 1 minute away ("FlowState is locked", Unlock with Face ID, the passcode as
  fallback); the app switcher shows the cover. Siri and the icon's long press still log.
- **Backup, Export as spreadsheet:** a sheet lists food.csv, weights.csv, measurements.csv and sets.csv
  with row counts and shares all 4 as "FlowState 2026-12-02.zip". Each value has a unit column, as
  typed (tape in the unit shown); not encrypted, no photos, and never a restore path.
