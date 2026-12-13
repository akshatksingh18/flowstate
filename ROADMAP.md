# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Done (builds 63–68)

Each item is in features.md; the iteration's commit holds its detail.

- **Iteration 1 (build 63):** quick add on the add-food sheet; Today's food note against midnight;
  clearer bank, Strain caption and 7-day strip wording.
- **Iteration 2 (build 64):** favorites (swipe, form switch, ★ in My foods); quick add from the
  search field; Add again today.
- **Iteration 3, 6 and 9 (consolidation):** files kept under 500 lines (`FoodAddMeal.swift`,
  `DemoMode.swift`, `LiftSplit.swift`), docs under 95% of their budgets, done iterations folded here, Weekly change's
  dates every third week again (all 12 ran together).
- **Iteration 4 (build 65):** Strain to aim for on Today's plan; log the sets left as shown; CI in
  parallel jobs (setup.md).
- **Iteration 5 (build 66):** steps by hour on Strain; one more rep before more load.
- **Iteration 7 (build 67):** a lift footer says when an exercise stalled (no new best in 3
  sessions) and why the first set offers one more rep.
- **Iteration 8 (build 68):** body fat from a smart scale on Body, as a 12-week direction only.

Checked and already built, so not batched: rest or sick days, usual foods by meal, sets per muscle,
Today's plan from Recovery, moods, tags against Recovery, last time's load.

## Iteration 10: keeping it off (feature iteration, build 69)

Research: Bevel's latest (check-ins in its AI, a timeline and training calendar) and MacroFactor's
2026 (AI food logging, Live Activity, warm-ups) are AI, widgets or built. The research list's next
non-Watch idea was 26, keep-it-off; STOP Regain's zones are 3 lb and 5 lb above the starting weight.

- [x] **Keeping it off:** maintaining straight after a cut, Body's hero compares the 7-day mean with
  the one the cut ended on, in the trial's zones.

## Iteration 11: a warm-up ramp (feature iteration, build 70)

Research: MacroFactor's May 2026 note on warm-ups in lifting programs. FlowState marks warm-ups and
repeats last time's, but offers none for an exercise warmed up for the first time. A specific
warm-up of 6 reps at 40% then 80% of the training load raised bench press output in 40 trained
men ([Ribeiro 2020](https://pubmed.ncbi.nlm.nih.gov/32971729/)); squats did better after one set
at 80%, so the ramp is an offer, not a rule.

- [x] **Warm-up ramp:** with no warm-ups last time, the first two warm-ups offer 6 reps at 40% and
  80% of the set the exercise would start at (the bar counted for plates per side; none for
  added weight), and the footer says so.

## Next iterations

- Iteration 12: consolidation.
- Iteration 13 (feature): research first; widgets stay behind the Widget Check.

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A plate calculator: the lift session already names the plates for each set.
- CI: a compile cache (the simulator build takes 1.5 minutes, the Release build is off the critical
  path) and booting the simulator during the build (it slowed the build to 8 minutes).
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
