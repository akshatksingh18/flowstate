# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Iteration 1: clarity and quick add (feature iteration, build 63, done)

Audit: the demo screenshots read as a user would, against Bevel, WHOOP, Athlytic, Gentler Streak
and MacroFactor. FlowState already covers their main ideas (scores, strain, journal-style tags,
fast food logging), so the gaps are wording that contradicts itself and one missing fast path.

- [x] **Quick add** on the add-food sheet: calories, with optional protein, carbs and fat and a
  name, logged without making a food (MacroFactor's and MyFitnessPal's quick add). Written to
  Health like any entry.
- [x] **Today's food note against midnight:** on today it compares the goal with the calories
  burned by midnight, not so far, which read as "your goal is 1,800 kcal more than you've burned"
  every morning.
- [x] **Food's bank sentence:** "This week's savings raise today to 2,741 kcal" sat under a ring
  still counting down from 2,700; it now says the savings leave room for up to 2,741 today.
- [x] **Strain's caption:** "Run 8.0 of it" reads "8.0 from Run".
- [x] **Train's last 7 days strip:** its last day reads Today, so the rolling strip isn't read as
  the Monday-first week chart below it.

## Iteration 2: favorites and faster repeats (feature iteration, build 64, done)

From MacroFactor's logger, whose Favorites bar sits above recent foods and logs the saved serving
in one tap. Checked and already built, so left out: rest or sick days (Gentler Streak), usual foods
by meal (MacroFactor's hourly picks), sets per muscle (WHOOP, Hevy), Today's plan from Recovery
(Athlytic, Bevel).

- [x] **Favorites:** a leading swipe stars a food; starred foods lead the add sheet's Recent page
  at the amount last logged and leave the Recent list.
- [x] **Favorite switch** in the food form, so a star is found without the swipe.
- [x] **★ on starred foods** in My foods.
- [x] **Quick add from the search field:** "450", "450 kcal" or "1900 kJ" offers a quick add,
  filled in, instead of reading a meal.
- [x] **Add again today** on a logged entry's amount page, the way back to a quick add, which
  isn't in Recent.

## Iteration 3: consolidation (no new features, no new build, done)

- [x] **The add sheet split:** the typed meal and quick add's search reading move to
  `FoodAddMeal.swift`, leaving `FoodAddView.swift` at 374 lines, under the 500-line warning.
- [x] **architecture.md under 95% of its budget:** the weekly bank's formulas move to scores.md,
  which owns formulas; the add sheet's look moves to design.md.
- [x] **The add sheet's footer** from four sentences to three.

## Iteration 4: a target and a shortcut (feature iteration, build 65, done)

Research: Bevel's 2026 releases (Intelligence, Biological Age, health records, autofill of a
session's remaining sets, a plate calculator), MacroFactor's (AI food logging, Workouts with Live
Activity, reps-first progression), Athlytic's (workout suggestions with a projected exertion, an
hourly steps chart, a weekly energy widget). Most are AI (ruled out), widgets (waiting on the
Widget Check) or already built, so the batch is two items, not 5–8.

- [x] **Strain to aim for** on Today's plan, Athlytic's target exertion from your own usual Strain:
  the top half on green, the bottom half on yellow, under it on red, with today's so far.
- [x] **Log the sets left as shown** in a lift session, Bevel's autofill: the planned sets left at the
  shown load and reps, for sets done but not logged one by one.
- [x] **Faster CI** (asked by Akshat): unit tests, the IPA and three screenshot parts run in
  parallel, so a run takes 28–35 minutes, not 73; watch the **Unit tests** check (9 minutes)
  before moving on. Each shot waits for the app's ready signal: a demo launch takes 9–19 seconds to
  settle, so the old fixed 8 seconds was sometimes too short, not too long. No compile cache: the
  simulator build takes 1.5 minutes and the 9-minute Release build is off the critical path.
  Booting the simulator during the build was tried and slowed the build to 8 minutes.

## Iteration 5: steps by the hour, reps first (feature iteration, build 66, done)

Checked against the code: Today's Steps tile and Strain show only the day's total, and a lift's
greyed fields repeat last time's set, so a rep range says when to go up but never offers the next rep.

- [x] **Steps by hour** on Strain (Athlytic's hourly steps): a bar for each hour of the day, iPhone
  and Watch counted once, with the day's total and its busiest hour; days read before it show none.
- [x] **One more rep first** (MacroFactor's reps-first progression): with a rep range, a session's
  first set offers last time's load with one more rep, up to the top; once every set reached the
  top, the next load at the bottom of the range.

## Iteration 6: consolidation (no new features, no new build, done)

- [x] **Steps by hour checked** in the screenshots: Strain shows the bars under its heart rate.
- [x] **Two files away from the 500-line warning:** the demo launch's switches move to
  `DemoMode.swift` (DemoData 495 → 375 lines), the split to `LiftSplit.swift` (LiftModels 487 → 408).
- [x] **architecture.md off 95% of its budget:** the backup reminders' rules move to features.md,
  which owns behaviour.

## Iteration 7: a stall and the extra rep, said (feature iteration, build 67)

Research: Gentler Streak 6.0 (a wellbeing timeline, a custom dashboard, morning check-ins), WHOOP's
2026 (sets and reps from other apps, a muscle map, Behavior Insights, AI features), Hevy's (Trainer
with auto-progression, suggested starting weights, a reminder when progress stalls). Most are built
(moods, tags against Recovery, sets per muscle, last time's load) or AI. `LiftProgress.trend`
already finds a stall but nothing shows it.

- [x] **No new best in 3 sessions** (Hevy's stall reminder): an exercise's footer says so before its
  first set, when its last three sessions beat none of the earlier ones.
- [x] **Why one more rep:** with a rep range, the first set's footer names last time's reps beside the
  one more it offers.

## Iteration 8: body fat from a smart scale (feature iteration, build 68)

Research: the open idea F7 (now built, off the research list) waited on a new read; smart
scales (Withings, Eufy, Renpho) write body fat to Apple Health beside the weight, and missed DXA fat
mass by 2–4 kg ([JMIR 2021](https://mhealth.jmir.org/2021/4/e22487)), so the direction is all it says.

- [x] **Body fat, a trend:** Body reads other apps' body fat from Health (read live, not stored) and,
  with 4 readings over 3 weeks in the last 12, says the first two weeks' average against the last
  two's, with the scale's limit under it. The read joins the permission sheet's "asks once".

## Next iterations

- Iteration 9: consolidation.
- Iteration 10 (feature): research first; widgets stay behind the Widget Check.

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A plate calculator: the lift session already names the plates for each set.
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
