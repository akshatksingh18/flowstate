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

## Next iterations

- Iteration 10 (feature): research first; widgets stay behind the Widget Check.
- Iteration 11 (feature), then 12: consolidation.

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A plate calculator: the lift session already names the plates for each set.
- CI: a compile cache (the simulator build takes 1.5 minutes, the Release build is off the critical
  path) and booting the simulator during the build (it slowed the build to 8 minutes).
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
