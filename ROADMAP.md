# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Done (builds 63–75)

Each item is in features.md; the iteration's commit holds its detail.

- **Iteration 1 (build 63):** quick add on the add-food sheet; Today's food note against midnight;
  clearer bank, Strain caption and 7-day strip wording.
- **Iteration 2 (build 64):** favorites (swipe, form switch, ★ in My foods); quick add from the
  search field; Add again today.
- **Iterations 3, 6, 9, 12 and 21 (consolidation):** files kept under 500 lines
  (`FoodAddMeal.swift`, `DemoMode.swift`, `LiftSplit.swift`), docs under 95% of their budgets, done
  iterations folded here, Weekly change's dates every third week again (all 12 ran together), phone
  checks in build order, What's new kept to 8 lines by folding older builds into one.
- **Iteration 4 (build 65):** Strain to aim for on Today's plan; log the sets left as shown; CI in
  parallel jobs (setup.md).
- **Iteration 5 (build 66):** steps by hour on Strain; one more rep before more load.
- **Iteration 7 (build 67):** a lift footer says when an exercise stalled (no new best in 3
  sessions) and why the first set offers one more rep.
- **Iteration 8 (build 68):** body fat from a smart scale on Body, as a 12-week direction only.
- **Iteration 10 (build 69):** keeping it off after a cut, in STOP Regain's zones (Wing 2006).
- **Iteration 11 (build 70):** a warm-up ramp of 6 reps at 40% and 80% when last time had none
  (Ribeiro 2020).
- **Iteration 13 (build 71):** Trends counts the days at 7,000 steps, past which a review of 57
  studies found little more gain ([Ding 2025](https://pubmed.ncbi.nlm.nih.gov/40713949/)).
- **Iteration 14 (build 72):** Sleep's weekend shift, the later middle of weekend nights, as context
  ([Zhang 2022](https://doi.org/10.3389/fendo.2022.1008820)).
- **Iterations 16–18 (builds 73–74, Akshat's list):** what to eat today for the goal's rate; blood
  pressure in the AHA/ACC categories; the week plan with runs sent to the Watch; widgets and the
  lock-screen rest timer in a separate IPA; Watch calorie accuracy in calories.md; the code map,
  lift and Body rules and mockup index given their own docs.
- **Iterations 19–20 (build 75, round I):** mocked up from Bevel's Update Template, Hevy's routine
  notes and SmartGym's year in review; Akshat picked I1 A, I2 B, I3 A: keep a session's changes in
  the split from its summary, a note per split workout, sets per muscle over 12 weeks.

Checked and already built, so not batched: rest or sick days, usual foods by meal, sets per muscle,
Today's plan from Recovery, moods, tags against Recovery, last time's load. Bevel's timeline and
training calendar wait on the week plan (research item 23); MacroFactor's AI logging is AI.
Gentler Streak's symptom log is covered by tags; a year-against-year review waits for a second year.

## Iteration 22: round J mockups (feature iteration, no build)

Research, Dec 2026: Apple's Gym Strength (Fitness+, iOS 27.3) builds sessions around focus areas you
pick; Bevel 3.1.1 updates a template without asking; Athlytic 26.5 adds a weekly widget; Hevy works
inside ChatGPT; MacroFactor shipped nothing after July. The first two change lift screens, so they
are mocked up ([mockups/round-j.html](mockups/round-j.html)); the rest are checked in
[research/enhancements.md](research/enhancements.md).

Akshat picked the suggested options (J1 A, J2 A).

## Iteration 23: round J (feature iteration, build 76)

- [x] **For your fewest** (J1 A): Add exercise lists exercises done before for the two fewest-trained
  muscles first. J2 A leaves the summary asking, as in build 75.

## Next iterations

Iteration 24 is consolidation.

Before a change alters a rule, search the tests for the old behaviour: build 70 first failed on a
test that pinned "no warm-up offer without history", and build 75 on What's new's 8-line cap.

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A plate calculator: the lift session already names the plates for each set.
- CI: a compile cache (the simulator build takes 1.5 minutes, the Release build is off the critical
  path) and booting the simulator during the build (it slowed the build to 8 minutes).
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
