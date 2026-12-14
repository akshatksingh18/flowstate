# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Done (builds 63–70)

Each item is in features.md; the iteration's commit holds its detail.

- **Iteration 1 (build 63):** quick add on the add-food sheet; Today's food note against midnight;
  clearer bank, Strain caption and 7-day strip wording.
- **Iteration 2 (build 64):** favorites (swipe, form switch, ★ in My foods); quick add from the
  search field; Add again today.
- **Iterations 3, 6, 9 and 12 (consolidation):** files kept under 500 lines (`FoodAddMeal.swift`,
  `DemoMode.swift`, `LiftSplit.swift`), docs under 95% of their budgets, done iterations folded
  here, Weekly change's dates every third week again (all 12 ran together), phone checks in build
  order.
- **Iteration 4 (build 65):** Strain to aim for on Today's plan; log the sets left as shown; CI in
  parallel jobs (setup.md).
- **Iteration 5 (build 66):** steps by hour on Strain; one more rep before more load.
- **Iteration 7 (build 67):** a lift footer says when an exercise stalled (no new best in 3
  sessions) and why the first set offers one more rep.
- **Iteration 8 (build 68):** body fat from a smart scale on Body, as a 12-week direction only.
- **Iteration 10 (build 69):** keeping it off after a cut, in STOP Regain's zones (Wing 2006).
- **Iteration 11 (build 70):** a warm-up ramp of 6 reps at 40% and 80% when last time had none
  (Ribeiro 2020).

Checked and already built, so not batched: rest or sick days, usual foods by meal, sets per muscle,
Today's plan from Recovery, moods, tags against Recovery, last time's load. Bevel's timeline and
training calendar wait on the week plan (research item 23); MacroFactor's AI logging is AI.

## Iteration 13: steps at 7,000 (feature iteration, build 71)

Research: Hevy, Strong and Bevel shipped nothing new in lift logging this month that FlowState
lacks. A 2025 review of 57 studies ([Ding 2025](https://pubmed.ncbi.nlm.nih.gov/40713949/)) found
the risk of death 47% lower at 7,000 steps than at 2,000, with little more gained past it. Trends
showed steps with no reference, so the footer now counts the days at 7,000 or more, as a fact
rather than a target or a streak.

- [x] **Steps at 7,000:** Trends' Steps footer says on how many of the shown days steps reached
  7,000, and why that number.

## Iteration 14: the weekend shift (feature iteration, build 72)

Research: Sleep shows regularity night to night but not the weekly pattern behind much of it.
Social jetlag, the later middle of sleep on free days, went with a larger waist in a review of 27
studies ([Zhang 2022](https://doi.org/10.3389/fendo.2022.1008820)) and more overweight in one of
43 ([Obes Rev 2024](https://pubmed.ncbi.nlm.nih.gov/38072635/)); both observed, so it is a line of
context, not a score.

- [x] **Weekend shift:** Sleep's Sleep times panel says how much later the middle of weekend nights
  sits than weeknights' over 4 weeks, with the waist finding from an hour.

## Iterations 16–18: Akshat's list (builds 73 and on)

Akshat asked for blood pressure, the week plan, widgets with a lock-screen rest timer, a clear
"eat this much today for your deficit" number and research on the Watch's workout calories. Their
results are checked on the phone (todo.md).

- [x] **What to eat today** (build 73): Today's Food says the midnight burn less the body goal's
  rate at 7,700 kcal per kg, and how far today's food is from it.
- [x] **Blood pressure** (build 73): a cuff's readings on Body, 4 weeks averaged in the AHA/ACC
  categories ([2025 guideline](https://doi.org/10.1161/CIR.0000000000001356)).
- [x] **Week plan** (build 74): lift and run days in Settings, Today's line with a missed day carried,
  runs sent to the Watch's Workout app through WorkoutKit.
- [x] **Widgets and the lock-screen rest timer** (build 74): a widgets IPA beside the plain one,
  since free signing of extensions is unproven (todo.md 3.10).
- [x] **Watch calories** research in calories.md: accuracy by workout type and how to set up the Watch.
- [x] **Docs consolidation:** the code map in code-map.md (folder by folder, every file), the lift
  and Body rules in lifts-and-body.md, the mockup index in mockups/CLAUDE.md.

## Iteration 19: round I mockups (feature iteration, no build)

Research, Dec 2026: Bevel saves a finished workout back into its template; Hevy 3.2.2 pins notes to
a routine; SmartGym 8.2's year in review names a muscle to train more and compares with last year;
Gentler Streak 6.0 logs symptoms and mood. The first three are lift-log screen changes, so they are
mocked up first ([mockups/round-i.html](mockups/round-i.html)); the last two are checked in
[research/enhancements.md](research/enhancements.md).

Akshat picked the suggested options (I1 A, I2 B, I3 A).

## Iteration 20: round I (feature iteration, build 75)

- [x] **Keep a session's changes** (I1 A): the finish summary's Different from the split, with Undo.
- [x] **A workout's note** (I2 B): under the session's header and on Train's next session.
- [x] **Sets per muscle over 12 weeks** (I3 A): a switch on the panel, the fewest named, no target.

## Next iterations

Iteration 21 is consolidation.

Before a change alters a rule, search the tests for the old behaviour: build 70 first failed on a
test that pinned "no warm-up offer without history".

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A plate calculator: the lift session already names the plates for each set.
- CI: a compile cache (the simulator build takes 1.5 minutes, the Release build is off the critical
  path) and booting the simulator during the build (it slowed the build to 8 minutes).
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
